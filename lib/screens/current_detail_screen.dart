import 'package:flutter/material.dart';

import '../custom_sources/store.dart';
import '../downloads/download_actions.dart';
import '../free_movies/custom_catalog.dart';
import '../free_movies/free_movie.dart';
import '../itunes.dart';
import '../models/video_quality.dart';
import '../personalization.dart';
import '../share.dart';
import '../theme.dart';
import '../widgets/inline_player.dart';
import '../widgets/ken_burns.dart';
import '../widgets/personalization_widgets.dart';
import '../widgets/ratings_reviews.dart';
import 'player_screen.dart';

/// Movie detail with in-app full-movie playback & download only.
/// Shows OUT NOW / NOT YET OUT, then resolves a full .mp4 from (in order) a
/// user-connected source, your custom catalogue, or the public-domain archive —
/// surfaced as "Watch Full Movie" + "Download Full Movie (.mp4)".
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
  bool _resolvedOnce = false;
  FreeMovie? _fullMovie; // from custom catalogue or public-domain archive
  String? _customUrl; // user-connected source

  // Inline-player stream (resolved lazily on the play tap, then cached so the
  // "Watch Full Movie" button reuses it).
  String? _streamUrl;
  String? _streamDownload;
  List<VideoQuality> _streamQualities = const [];
  String? _streamSub;

  CurrentMovie get m => widget.movie;
  String get _title => _d?.title ?? m.title;
  String get _poster => _d?.posterUrl ?? m.posterUrl;
  bool get _hasFull => _customUrl != null || _fullMovie != null;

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
    _resolveSources();
  }

  bool get _isReleased {
    final d = _d;
    if (d != null) return d.isReleased;
    final y = int.tryParse(m.year ?? '');
    if (y == null) return true;
    return y <= DateTime.now().year;
  }

  String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');

  bool _match(FreeMovie x, String want) {
    final t = _norm(x.title);
    return t.contains(want) || want.contains(t);
  }

  Future<void> _resolveSources() async {
    if (_resolvedOnce || _customUrl != null) return;
    _resolvedOnce = true;
    setState(() => _resolving = true);
    FreeMovie? found;
    final want = _norm(_title);
    try {
      final custom = await CustomCatalog().search(_title);
      for (final x in custom) {
        if (_match(x, want)) {
          found = x;
          break;
        }
      }
      if (found == null) {
        final pd = await _catalog.searchPublicDomain(_title, rows: 4);
        for (final x in pd) {
          if (_match(x, want)) {
            found = x;
            break;
          }
        }
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _fullMovie = found;
      _resolving = false;
    });
  }

  // ---- actions ----------------------------------------------------------

  void _play(String url,
      {String? downloadLink, List<VideoQuality> qualities = const [], String? subtitleUrl}) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PlayerScreen(
        url: url,
        title: _title,
        downloadLink: downloadLink,
        track: true,
        trackKind: 'current',
        trackPoster: _poster,
        qualities: qualities,
        subtitleUrl: subtitleUrl,
      ),
    ));
  }

  void _snack(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  /// Lazy resolve for the inline preview player: fetch a stream URL only when
  /// the user taps play, then cache it. The inline player auto-starts once
  /// [_streamUrl] is set.
  Future<void> _resolveInline() async {
    if (_streamUrl != null) return;
    if (_customUrl != null) {
      setState(() {
        _streamUrl = _customUrl;
        _streamDownload = _customUrl!.contains('.mp4') ? _customUrl : null;
      });
      return;
    }
    final full = _fullMovie;
    if (full == null) return;
    setState(() => _resolving = true);
    try {
      final src = await _catalog.resolve(full);
      if (!mounted) return;
      setState(() {
        _streamUrl = src.streamUrl;
        _streamDownload = src.downloadUrl;
        _streamQualities = src.qualities;
        _streamSub = src.subtitleUrl;
        _resolving = false;
      });
    } catch (_) {
      if (mounted) setState(() => _resolving = false);
      _snack('Could not open this movie.');
    }
  }

  Future<void> _watchFull() async {
    // Reuse an already-resolved inline stream.
    if (_streamUrl != null) {
      _play(_streamUrl!,
          downloadLink: _streamDownload,
          qualities: _streamQualities,
          subtitleUrl: _streamSub);
      return;
    }
    if (_customUrl != null) {
      _play(_customUrl!, downloadLink: _customUrl!.contains('.mp4') ? _customUrl : null);
      return;
    }
    final full = _fullMovie;
    if (full == null) return;
    setState(() => _resolving = true);
    try {
      final src = await _catalog.resolve(full);
      if (!mounted) return;
      setState(() {
        _streamUrl = src.streamUrl;
        _streamDownload = src.downloadUrl;
        _streamQualities = src.qualities;
        _streamSub = src.subtitleUrl;
      });
      _play(src.streamUrl,
          downloadLink: src.downloadUrl,
          qualities: src.qualities,
          subtitleUrl: src.subtitleUrl);
    } catch (_) {
      _snack('Could not open this movie.');
    } finally {
      if (mounted) setState(() => _resolving = false);
    }
  }

  Future<void> _downloadFull() async {
    if (_customUrl != null) {
      await startDownload(context, _customUrl!, '$_title.mp4', poster: _poster);
      return;
    }
    final full = _fullMovie;
    if (full == null) return;
    setState(() => _resolving = true);
    try {
      final src = await _catalog.resolve(full);
      if (!mounted) return;
      await startDownload(context, src.downloadUrl, '$_title.mp4', poster: _poster);
    } catch (_) {
      _snack('Could not start the download.');
    } finally {
      if (mounted) setState(() => _resolving = false);
    }
  }

  Future<void> _connectSource() async {
    final controller = TextEditingController(text: _customUrl ?? '');
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text('Connect a source', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Paste a direct .mp4 or .m3u8 link for this title. It is saved on '
              'your device and plays / downloads as the full movie here.',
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
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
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
    if (!lower.startsWith('http') || !(lower.contains('.mp4') || lower.contains('.m3u8'))) {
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
    // When the movie is out and a playable source exists, lead with the
    // MovieBox-style inline preview player instead of the poster hero.
    final showInline = released && _hasFull;
    return Scaffold(
      backgroundColor: kBackground,
      body: CustomScrollView(
        slivers: [
          if (showInline) ...[
            SliverAppBar(
              pinned: true,
              backgroundColor: Colors.black,
              elevation: 0,
              title: Text(_title, maxLines: 1, overflow: TextOverflow.ellipsis),
              actions: [
                IconButton(
                  tooltip: 'Share',
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () => shareLink(context, title: _title),
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: InlinePlayer(
                streamUrl: _streamUrl,
                title: _title,
                poster: _poster,
                downloadLink: _streamDownload,
                qualities: _streamQualities,
                subtitleUrl: _streamSub,
                trackKind: 'current',
                resolving: _resolving && _streamUrl == null,
                onRequestResolve: _resolveInline,
              ),
            ),
          ] else
            SliverAppBar(
              expandedHeight: 360,
              pinned: true,
              backgroundColor: kBackground,
              actions: [
                IconButton(
                  tooltip: 'Share',
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () => shareLink(context, title: _title),
                ),
              ],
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
                      if ((d?.genre ?? m.genre) != null) _chip((d?.genre ?? m.genre)!),
                      if (d?.rating != null && d!.rating!.isNotEmpty) _chip(d.rating!),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_loadingDetail)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: LinearProgressIndicator(minHeight: 2),
                    ),
                  _actionBar(),
                  if (d?.description != null) ...[
                    const SizedBox(height: 18),
                    Text(d!.description!,
                        style: const TextStyle(
                            color: Color(0xFFCFCFD6), height: 1.45, fontSize: 14)),
                  ],
                  const SizedBox(height: 22),
                  RatingsReviews(
                    ref: MediaRef(
                      refId: 'current:${m.id}',
                      kind: 'current',
                      title: _title,
                      posterUrl: _poster,
                    ),
                  ),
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

  Widget _actionBar() {
    final busy = _resolving;
    final canPlay = _hasFull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(
            child: _btn(
              label: 'Watch Full Movie',
              icon: Icons.play_arrow,
              primary: true,
              spinner: busy && canPlay,
              onTap: busy || !canPlay ? null : _watchFull,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _btn(
              label: 'Download Full Movie',
              icon: Icons.download,
              accent: true,
              onTap: busy || !canPlay ? null : _downloadFull,
            ),
          ),
        ]),
        const SizedBox(height: 10),
        if (!canPlay && busy)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: kMuted)),
              SizedBox(width: 8),
              Text('Finding the full movie…',
                  style: TextStyle(color: kMuted, fontSize: 12.5)),
            ]),
          )
        else if (!canPlay)
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text(
              'Full movie not available in-app yet. Connect a direct .mp4 source '
              'below to watch & download it here.',
              style: TextStyle(color: kMuted, fontSize: 12.5, height: 1.4),
            ),
          ),
        _connectBtn(connected: _customUrl != null),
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
        disabledBackgroundColor: kSurfaceAlt,
        disabledForegroundColor: kMuted,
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
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
        child: Text(text,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6)),
      );

  Widget _chip(String text, {Color color = kSurfaceAlt}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(5)),
        child: Text(text,
            style: const TextStyle(
                fontSize: 12, color: Colors.white, fontWeight: FontWeight.w600)),
      );
}
