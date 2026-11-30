import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../anime/anilist.dart';
import '../anime/anime_models.dart';
import '../anime/animedoc.dart';
import '../models/video_quality.dart';
import '../personalization.dart';
import '../share.dart';
import '../theme.dart';
import '../widgets/episode_sources.dart';
import '../widgets/inline_player.dart';
import '../widgets/personalization_widgets.dart';
import 'player_screen.dart';

/// Unified anime details page. Metadata comes from the title's provider
/// (AniList/Jikan/AnimeDoc); playback is resolved on demand through AnimeDoc
/// (authorized stream) with a free public-domain fallback (Internet Archive).
class AnimeTitleDetailScreen extends StatefulWidget {
  final AnimeTitle anime;
  const AnimeTitleDetailScreen({super.key, required this.anime});

  @override
  State<AnimeTitleDetailScreen> createState() => _AnimeTitleDetailScreenState();
}

class _AnimeTitleDetailScreenState extends State<AnimeTitleDetailScreen> {
  final _animedoc = AnimeDocService();
  final _anilist = AniListService();

  AniListDetail? _detail;
  bool _resolving = false;
  int _episode = 1;

  // Inline-player state for the currently-selected episode. Resolved lazily
  // (AnimeDoc quota is only spent when the user actually taps play) and cached
  // so the full-screen "Watch" button reuses the same stream.
  String? _streamUrl;
  List<VideoQuality> _qualities = const [];
  String? _subtitleUrl;

  AnimeTitle get a => _detail?.title ?? widget.anime;
  bool get _isSeries => !widget.anime.isMovie && (widget.anime.format ?? '') != '';

  @override
  void initState() {
    super.initState();
    if (widget.anime.provider == AnimeProvider.anilist) {
      final id = int.tryParse(widget.anime.id);
      if (id != null) {
        _anilist.detail(id).then((d) {
          if (mounted && d != null) setState(() => _detail = d);
        });
      }
    }
  }

  /// Resolve a playable source for the current episode (AnimeDoc authorized
  /// stream). Returns null if nothing playable was found.
  Future<AnimePlayback?> _doResolve() async {
    AnimePlayback? pb;
    try {
      if (widget.anime.provider == AnimeProvider.animedoc &&
          (widget.anime.detailPath ?? '').isNotEmpty) {
        pb = await _animedoc.mediaSources(
          subjectId: widget.anime.id,
          detailPath: widget.anime.detailPath!,
          se: widget.anime.isMovie ? 0 : 1,
          ep: widget.anime.isMovie ? 0 : _episode,
        );
      } else {
        pb = await _animedoc.resolvePlayback(
          a.title,
          year: a.year,
          se: widget.anime.isMovie ? 0 : 1,
          ep: widget.anime.isMovie ? 0 : _episode,
        );
      }
    } catch (_) {}
    return pb;
  }

  void _cache(AnimePlayback pb) {
    _streamUrl = pb.best!.url;
    _qualities =
        pb.sources.map((s) => VideoQuality(label: s.label, url: s.url)).toList();
    _subtitleUrl = pb.subtitles.isNotEmpty ? pb.subtitles.first.url : null;
  }

  void _freeFallback() {
    if (!AnimeDocService.available) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'AnimeDoc daily quota reached — showing free public-domain sources instead.'),
      ));
    }
    showTitleSources(context, a.title, year: a.year, image: a.posterUrl);
  }

  /// Lazy resolve for the inline player: spends AnimeDoc quota only on the
  /// user's play tap, then the inline player auto-starts once [_streamUrl] is set.
  Future<void> _resolveInline() async {
    if (_streamUrl != null) return;
    setState(() => _resolving = true);
    final pb = await _doResolve();
    if (!mounted) return;
    if (pb != null && !pb.isEmpty) {
      setState(() {
        _cache(pb);
        _resolving = false;
      });
      return;
    }
    setState(() => _resolving = false);
    _freeFallback();
  }

  /// Full-screen "Watch". Reuses the inline stream when it's already resolved.
  Future<void> _watch() async {
    if (_streamUrl != null) {
      _openFull(_streamUrl!, _qualities, _subtitleUrl);
      return;
    }
    setState(() => _resolving = true);
    final pb = await _doResolve();
    if (!mounted) return;
    setState(() => _resolving = false);
    if (pb != null && !pb.isEmpty) {
      setState(() => _cache(pb));
      _openFull(_streamUrl!, _qualities, _subtitleUrl);
      return;
    }
    _freeFallback();
  }

  void _openFull(String url, List<VideoQuality> qualities, String? sub) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PlayerScreen(
        url: url,
        title: _isSeries ? '${a.title} — E$_episode' : a.title,
        qualities: qualities,
        subtitleUrl: sub,
        track: true,
        trackKind: 'anime',
        trackPoster: a.posterUrl,
      ),
    ));
  }

  /// Switch episode — clears the cached stream so the inline player resets to a
  /// fresh poster/play state for the new episode.
  void _setEpisode(int e) {
    setState(() {
      _episode = e;
      _streamUrl = null;
      _qualities = const [];
      _subtitleUrl = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final poster = a.posterUrl;
    final banner = (a.bannerUrl ?? '').isNotEmpty ? a.bannerUrl : poster;
    return Scaffold(
      backgroundColor: kBackground,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: Colors.black,
            elevation: 0,
            title: Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                icon: const Icon(Icons.ios_share),
                onPressed: () => shareLink(context, title: a.title),
              ),
            ],
          ),
          // MovieBox-style inline preview player (plays in place; expand for
          // full screen). Resolves the AnimeDoc stream lazily on the play tap.
          SliverToBoxAdapter(
            child: InlinePlayer(
              key: ValueKey('anime-ep-$_episode'),
              streamUrl: _streamUrl,
              title: _isSeries ? '${a.title} — E$_episode' : a.title,
              poster: ((banner ?? '').isNotEmpty ? banner! : (poster ?? '')),
              qualities: _qualities,
              subtitleUrl: _subtitleUrl,
              trackKind: 'anime',
              resolving: _resolving,
              onRequestResolve: _resolveInline,
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if ((poster ?? '').isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: CachedNetworkImage(
                            imageUrl: poster!, width: 92, height: 138, fit: BoxFit.cover),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(a.title,
                            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                        if ((a.titleJapanese ?? '').isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(a.titleJapanese!,
                              style: const TextStyle(color: kMuted, fontSize: 13)),
                        ],
                        const SizedBox(height: 8),
                        SaveButtons(
                          refBuilder: () => MediaRef(
                            refId: '${a.provider.name}:${a.id}',
                            kind: 'anime',
                            title: a.title,
                            posterUrl: a.posterUrl,
                            payload: {'provider': a.provider.name, 'id': a.id},
                          ),
                        ),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    if (a.score != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                            color: kAccent, borderRadius: BorderRadius.circular(5)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.star, size: 13, color: Colors.white),
                          const SizedBox(width: 3),
                          Text(a.score!.toStringAsFixed(1),
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    if (a.year != null) _chip('${a.year}'),
                    if (a.format != null) _chip(_pretty(a.format!)),
                    if (a.episodes != null && a.episodes! > 0) _chip('${a.episodes} eps'),
                    if (a.status != null) _chip(_pretty(a.status!)),
                    if ((a.studio ?? '').isNotEmpty) _chip(a.studio!),
                  ]),
                  if (a.genres.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, runSpacing: 6, children: a.genres.map(_genre).toList()),
                  ],
                  if (_isSeries && (a.episodes ?? 0) > 1) ...[
                    const SizedBox(height: 14),
                    _episodePicker(),
                  ],
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                            backgroundColor: kAccent,
                            padding: const EdgeInsets.symmetric(vertical: 14)),
                        onPressed: _resolving ? null : _watch,
                        icon: _resolving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.play_arrow),
                        label: Text(_resolving ? 'Finding stream…' : 'Watch',
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                            backgroundColor: kSurfaceAlt,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14)),
                        onPressed: () => launchUrl(
                          Uri.parse(
                              'https://www.justwatch.com/us/search?q=${Uri.encodeQueryComponent(a.title)}'),
                          webOnlyWindowName: '_blank',
                          mode: LaunchMode.externalApplication,
                        ),
                        icon: const Icon(Icons.travel_explore, size: 18),
                        label: const Text('Where to watch'),
                      ),
                    ),
                  ]),
                  if ((a.synopsis ?? '').isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(a.synopsis!,
                        style: const TextStyle(
                            color: Color(0xFFCFCFD6), height: 1.45, fontSize: 14)),
                  ],
                  if (_detail?.related.isNotEmpty ?? false) ...[
                    const SizedBox(height: 22),
                    _miniRow('Related', _detail!.related),
                  ],
                  if (_detail?.recommendations.isNotEmpty ?? false) ...[
                    const SizedBox(height: 18),
                    _miniRow('More like this', _detail!.recommendations),
                  ],
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration:
                        BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
                    child: const Text(
                      'Watch resolves an authorized stream via AnimeDoc when available '
                      '(subtitles included); otherwise it opens free public-domain sources '
                      '(Internet Archive / Wikimedia). Licensed titles that aren\'t free use '
                      '"Where to watch".',
                      style: TextStyle(color: kMuted, fontSize: 12.5, height: 1.4),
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

  Widget _episodePicker() {
    final max = a.episodes ?? 1;
    return Row(children: [
      const Text('Episode', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      const SizedBox(width: 12),
      IconButton(
        onPressed: _episode > 1 ? () => _setEpisode(_episode - 1) : null,
        icon: const Icon(Icons.remove_circle_outline, color: kAccent),
      ),
      Text('$_episode',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
      IconButton(
        onPressed: _episode < max ? () => _setEpisode(_episode + 1) : null,
        icon: const Icon(Icons.add_circle_outline, color: kAccent),
      ),
      Text('of $max', style: const TextStyle(color: kMuted)),
    ]);
  }

  Widget _miniRow(String title, List<AnimeTitle> items) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white)),
      const SizedBox(height: 10),
      SizedBox(
        height: 210,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, i) => SizedBox(
            width: 118,
            child: GestureDetector(
              onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute(
                  builder: (_) => AnimeTitleDetailScreen(anime: items[i]))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: AspectRatio(
                    aspectRatio: 2 / 3,
                    child: (items[i].posterUrl ?? '').isNotEmpty
                        ? CachedNetworkImage(imageUrl: items[i].posterUrl!, fit: BoxFit.cover)
                        : const ColoredBox(color: kSurfaceAlt),
                  ),
                ),
                const SizedBox(height: 6),
                Text(items[i].title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.white)),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }

  String _pretty(String s) => s
      .split('_')
      .map((w) => w.isEmpty ? w : '${w[0]}${w.substring(1).toLowerCase()}')
      .join(' ');

  Widget _chip(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: kSurfaceAlt, borderRadius: BorderRadius.circular(5)),
        child: Text(t, style: const TextStyle(fontSize: 12, color: Colors.white)),
      );

  Widget _genre(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          border: Border.all(color: kAccent.withValues(alpha: 0.6)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(t, style: const TextStyle(fontSize: 12, color: Colors.white)),
      );
}
