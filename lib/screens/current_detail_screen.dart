import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../custom_sources/store.dart';
import '../downloads/download_actions.dart';
import '../free_movies/free_movie.dart';
import '../itunes.dart';
import '../personalization.dart';
import '../theme.dart';
import '../widgets/ken_burns.dart';
import '../widgets/personalization_widgets.dart';
import 'player_screen.dart';

/// Movie detail with automatic release-status handling:
/// - NOT YET OUT  → trailer preview only, download hidden, countdown badge.
/// - OUT NOW      → Watch + Download unlocked, resolved in order:
///     A) full public-domain .mp4 (Internet Archive),
///     B) commercial: preview .m4v player + download + provider deep-links,
///     C) a user-pasted .mp4/.m3u8 source ("Connect a source").
class CurrentDetailScreen extends StatefulWidget {
  final CurrentMovie movie;
  const CurrentDetailScreen({super.key, required this.movie});

  @override
  State<CurrentDetailScreen> createState() => _CurrentDetailScreenState();
}

class _CurrentDetailScreenState extends State<CurrentDetailScreen> {
  final _service = ItunesService();
  final _catalog = FreeMoviesCatalog();

  CurrentMovieDetail? _d;
  bool _loadingDetail = true;

  bool _resolving = false;
  FreeMovie? _pdMatch; // Step A
  String? _customUrl; // Step C
  bool _resolvedOnce = false;

  CurrentMovie get m => widget.movie;
  String get _title => _d?.title ?? m.title;
  String get _poster => _d?.posterUrl ?? m.posterUrl;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    CurrentMovieDetail? d;
    try {
      d = await _service.lookup(m.id);
    } catch (_) {}
    final custom = await CustomSources.get(m.id);
    if (!mounted) return;
    setState(() {
      _d = d;
      _customUrl = custom;
      _loadingDetail = false;
    });
    // Only resolve full/preview sources for released titles.
    if (_isReleased) _resolveSources();
  }

  bool get _isReleased {
    final d = _d;
    if (d != null) return d.isReleased;
    // No lookup yet: fall back to the summary year.
    final y = int.tryParse(m.year ?? '');
    if (y == null) return true;
    return y <= DateTime.now().year;
  }

  Future<void> _resolveSources() async {
    if (_resolvedOnce) return;
    _resolvedOnce = true;
    setState(() => _resolving = true);
    FreeMovie? pd;
    try {
      final matches = await _catalog.searchPublicDomain(_title, rows: 4);
      final want = _norm(_title);
      pd = matches.where((x) {
        final t = _norm(x.title);
        return t.contains(want) || want.contains(t);
      }).cast<FreeMovie?>().firstWhere((_) => true, orElse: () => null);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _pdMatch = pd;
      _resolving = false;
    });
  }

  String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');

  // ---- actions ----------------------------------------------------------

  Future<void> _open(String url) => launchUrl(Uri.parse(url),
      webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication);

  void _play(String url, String title, {String? downloadLink}) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PlayerScreen(
        url: url,
        title: title,
        downloadLink: downloadLink,
        track: true,
        trackKind: 'current',
        trackPoster: _poster,
      ),
    ));
  }

  Future<void> _watchFullMovie() async {
    final pd = _pdMatch;
    if (pd == null) return;
    setState(() => _resolving = true);
    try {
      final src = await _catalog.resolve(pd);
      if (!mounted) return;
      _play(src.streamUrl, _title, downloadLink: src.downloadUrl);
    } catch (_) {
      _snack('Could not open this title.');
    } finally {
      if (mounted) setState(() => _resolving = false);
    }
  }

  Future<void> _downloadFullMovie() async {
    final pd = _pdMatch;
    if (pd == null) return;
    setState(() => _resolving = true);
    try {
      final src = await _catalog.resolve(pd);
      if (!mounted) return;
      await startDownload(context, src.downloadUrl, '$_title.mp4', poster: _poster);
    } catch (_) {
      _snack('Could not start the download.');
    } finally {
      if (mounted) setState(() => _resolving = false);
    }
  }

  void _playCustom() {
    final u = _customUrl;
    if (u == null) return;
    _play(u, _title, downloadLink: u.endsWith('.mp4') ? u : null);
  }

  Future<void> _downloadCustom() async {
    final u = _customUrl;
    if (u == null) return;
    await startDownload(context, u, '$_title.mp4', poster: _poster);
  }

  void _snack(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _connectSource() async {
    final controller = TextEditingController(text: _customUrl ?? '');
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text('Connect a source',
            style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Paste a direct .mp4 or .m3u8 link for this title. '
              'It is saved on your device and streamable / downloadable here.',
              style: TextStyle(color: kMuted, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'https://…/movie.mp4',
                filled: true,
                fillColor: kSurfaceAlt,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAccent),
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Save & use'),
          ),
        ],
      ),
    );
    if (url == null || url.isEmpty) return;
    final lower = url.toLowerCase();
    if (!lower.startsWith('http') ||
        !(lower.contains('.mp4') || lower.contains('.m3u8'))) {
      _snack('Please paste a direct .mp4 or .m3u8 link.');
      return;
    }
    await CustomSources.set(m.id, url);
    if (!mounted) return;
    setState(() => _customUrl = url);
    _snack('Source connected.');
  }

  // ---- build ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final released = _isReleased;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 360,
            pinned: true,
            backgroundColor: kBackground,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  KenBurnsImage(url: _poster),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, kBackground],
                        stops: [0.4, 1.0],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(_title,
                            style: const TextStyle(
                                fontSize: 24, fontWeight: FontWeight.w800)),
                      ),
                      SaveButtons(
                        refBuilder: () => MediaRef(
                          refId: 'current:${m.id}',
                          kind: 'current',
                          title: _title,
                          posterUrl: _poster,
                          payload: {
                            'id': m.id,
                            'year': d?.year ?? m.year,
                            'genre': d?.genre ?? m.genre,
                            'appleUrl': d?.appleUrl ?? m.appleUrl,
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _statusBanner(released),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if ((d?.year ?? m.year) != null) _chip((d?.year ?? m.year)!),
                      if ((d?.genre ?? m.genre) != null)
                        _chip((d?.genre ?? m.genre)!),
                      if (d?.rating != null && d!.rating!.isNotEmpty)
                        _chip(d.rating!),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_loadingDetail)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: LinearProgressIndicator(minHeight: 2),
                    ),
                  _actionBar(released),
                  if (d?.description != null) ...[
                    const SizedBox(height: 18),
                    Text(d!.description!,
                        style: const TextStyle(
                            color: Color(0xFFCFCFD6),
                            height: 1.45,
                            fontSize: 14)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusBanner(bool released) {
    if (released) {
      return Row(children: [
        _badge('OUT NOW', kAccent),
        const SizedBox(width: 10),
        if (_d?.formattedReleaseDate != null)
          Text('Released ${_d!.formattedReleaseDate}',
              style: const TextStyle(color: kMuted, fontSize: 13)),
      ]);
    }
    final days = _d?.daysUntilRelease ?? 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAccent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kAccent.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _badge('NOT YET OUT', kAccent2),
          const SizedBox(height: 8),
          Text(
            _d?.formattedReleaseDate != null
                ? 'Available on ${_d!.formattedReleaseDate}'
                : 'Release date to be announced',
            style: const TextStyle(
                color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
          ),
          if (days > 0)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('In $days day${days == 1 ? '' : 's'}',
                  style: const TextStyle(color: kMuted, fontSize: 13)),
            ),
        ],
      ),
    );
  }

  Widget _actionBar(bool released) {
    final trailer = _d?.trailerUrl;

    // NOT YET OUT → trailer only, no download.
    if (!released) {
      return Row(children: [
        Expanded(
          child: _btn(
            label: 'Watch Trailer',
            icon: Icons.play_arrow,
            primary: true,
            onTap: trailer == null
                ? null
                : () => _play(trailer, '$_title — Trailer'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: _appleBtn()),
      ]);
    }

    // OUT NOW. Resolve order: custom → public-domain → commercial preview.
    final busy = _resolving;

    if (_customUrl != null) {
      final canDownload = _customUrl!.toLowerCase().contains('.mp4');
      return Column(children: [
        Row(children: [
          Expanded(
            child: _btn(
                label: 'Watch',
                icon: Icons.play_arrow,
                primary: true,
                onTap: _playCustom),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _btn(
              label: 'Download',
              icon: Icons.download,
              accent: true,
              onTap: canDownload ? _downloadCustom : null,
            ),
          ),
        ]),
        const SizedBox(height: 10),
        _connectBtn(connected: true),
      ]);
    }

    if (busy && _pdMatch == null) {
      return Row(children: [
        Expanded(
          child: _btn(label: 'Finding sources…', icon: Icons.sync, onTap: null, spinner: true),
        ),
      ]);
    }

    if (_pdMatch != null) {
      // Step A — full public-domain movie.
      return Column(children: [
        Row(children: [
          Expanded(
            child: _btn(
                label: 'Watch Full Movie',
                icon: Icons.play_arrow,
                primary: true,
                spinner: busy,
                onTap: busy ? null : _watchFullMovie),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _btn(
                label: 'Download (.mp4)',
                icon: Icons.download,
                accent: true,
                onTap: busy ? null : _downloadFullMovie),
          ),
        ]),
        const SizedBox(height: 10),
        _connectBtn(),
      ]);
    }

    // Step B — commercial release: preview + download preview + providers.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(
            child: _btn(
              label: 'Watch Preview',
              icon: Icons.play_arrow,
              primary: true,
              onTap: trailer == null
                  ? null
                  : () => _play(trailer, '$_title — Preview'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _btn(
              label: 'Download Preview',
              icon: Icons.download,
              accent: true,
              onTap: trailer == null
                  ? null
                  : () => startDownload(context, trailer,
                      '$_title (Preview).mp4', poster: _poster),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        const Text('Stream / Download full movie on:',
            style: TextStyle(
                color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(height: 10),
        _providerButtons(),
        const SizedBox(height: 12),
        _connectBtn(),
      ],
    );
  }

  Widget _providerButtons() {
    final t = Uri.encodeQueryComponent(_title);
    final providers = <_Prov>[
      _Prov('Apple TV', _d?.appleUrl ?? m.appleUrl ?? 'https://tv.apple.com/search?term=$t'),
      _Prov('YouTube Movies', 'https://www.youtube.com/results?search_query=$t+full+movie'),
      _Prov('Netflix', 'https://www.netflix.com/search?q=$t'),
      _Prov('Prime Video', 'https://www.primevideo.com/search/?phrase=$t'),
      _Prov('Showmax', 'https://www.showmax.com/eng/search?q=$t'),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final p in providers)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: kSurfaceAlt),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            onPressed: () => _open(p.url),
            icon: const Icon(Icons.open_in_new, size: 16),
            label: Text(p.name),
          ),
      ],
    );
  }

  Widget _connectBtn({bool connected = false}) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: connected ? kAccent : kMuted,
          side: BorderSide(color: connected ? kAccent : kSurfaceAlt),
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        onPressed: _connectSource,
        icon: Icon(connected ? Icons.link : Icons.add_link, size: 18),
        label: Text(connected ? 'Source connected — edit' : '+ Connect a source'),
      ),
    );
  }

  Widget _appleBtn() {
    final link = _d?.appleUrl ?? m.appleUrl;
    return _btn(
      label: 'Apple TV',
      icon: Icons.open_in_new,
      onTap: link == null ? null : () => _open(link),
    );
  }

  Widget _btn({
    required String label,
    required IconData icon,
    VoidCallback? onTap,
    bool primary = false,
    bool accent = false,
    bool spinner = false,
  }) {
    final bg = primary
        ? Colors.white
        : accent
            ? kAccent
            : kSurfaceAlt;
    final fg = primary ? Colors.black : Colors.white;
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        padding: const EdgeInsets.symmetric(vertical: 14),
      ),
      onPressed: onTap,
      icon: spinner
          ? SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: fg))
          : Icon(icon, size: 20),
      label: Text(label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700)),
    );
  }

  Widget _badge(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(text,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6)),
      );

  Widget _chip(String text, {Color color = kSurfaceAlt}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(text,
            style: const TextStyle(
                fontSize: 12, color: Colors.white, fontWeight: FontWeight.w600)),
      );
}

class _Prov {
  final String name;
  final String url;
  const _Prov(this.name, this.url);
}
