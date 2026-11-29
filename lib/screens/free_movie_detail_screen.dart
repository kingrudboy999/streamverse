import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../downloads/download_actions.dart';
import '../free_movies/free_movie.dart';
import '../personalization.dart';
import '../share.dart';
import '../theme.dart';
import '../widgets/ratings_reviews.dart';
import 'free_movies_screen.dart';
import 'player_screen.dart';

/// Detail page for a free movie: poster, metadata, synopsis, and working
/// Watch Now + Download buttons backed by a resolved direct MP4.
class FreeMovieDetailScreen extends StatefulWidget {
  final FreeMovie movie;
  const FreeMovieDetailScreen({super.key, required this.movie});

  @override
  State<FreeMovieDetailScreen> createState() => _FreeMovieDetailScreenState();
}

class _FreeMovieDetailScreenState extends State<FreeMovieDetailScreen> {
  final _catalog = FreeMoviesCatalog();
  PlayableSource? _source;
  bool _resolving = false;
  String? _error;
  List<FreeMovie> _related = const [];

  FreeMovie get movie => widget.movie;

  @override
  void initState() {
    super.initState();
    _resolve();
    _loadRelated();
  }

  CatalogCategory _categoryFor(String c) {
    final l = c.toLowerCase();
    if (l.contains('anime')) return CatalogCategory.anime;
    if (l.contains('chinese')) return CatalogCategory.chinese;
    if (l.contains('korean')) return CatalogCategory.korean;
    return CatalogCategory.all;
  }

  Future<void> _loadRelated() async {
    try {
      final list = await _catalog.fetchCategory(_categoryFor(movie.category), rows: 14);
      if (!mounted) return;
      final rel = list.where((m) => m.title != movie.title).take(12).toList();
      setState(() => _related = rel);
    } catch (_) {}
  }

  Future<PlayableSource?> _resolve() async {
    if (_source != null) return _source;
    setState(() {
      _resolving = true;
      _error = null;
    });
    try {
      final s = await _catalog.resolve(movie);
      if (!mounted) return null;
      setState(() {
        _source = s;
        _resolving = false;
      });
      return s;
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Could not find a playable file for this title.';
          _resolving = false;
        });
      }
      return null;
    }
  }

  Future<void> _watch() async {
    final s = _source ?? await _resolve();
    if (s == null || !mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PlayerScreen(
        url: s.streamUrl,
        title: movie.title,
        downloadLink: s.downloadUrl,
        track: true,
        trackKind: 'movie',
        trackPoster: movie.poster,
        qualities: s.qualities,
        subtitleUrl: s.subtitleUrl,
      ),
    ));
  }

  Future<void> _download() async {
    final s = _source ?? await _resolve();
    if (s == null || !mounted) return;
    await startDownload(context, s.downloadUrl, s.fileName, poster: movie.poster);
  }

  @override
  Widget build(BuildContext context) {
    final busy = _resolving;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 320,
            pinned: true,
            backgroundColor: kBackground,
            actions: [
              IconButton(
                tooltip: 'Share',
                icon: const Icon(Icons.share_outlined),
                onPressed: () => shareLink(context,
                    title: movie.title, archiveId: movie.archiveId),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: movie.posterDisplay,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Container(color: kSurfaceAlt),
                    errorWidget: (_, __, ___) => Container(
                      color: kSurfaceAlt,
                      alignment: Alignment.center,
                      child: const Icon(Icons.movie, color: kMuted, size: 48),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black87, kBackground],
                        stops: [0.3, 0.85, 1.0],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(movie.title,
                      style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.1)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (movie.year.isNotEmpty) _chip(movie.year),
                      ...movie.genre
                          .split(',')
                          .map((g) => g.trim())
                          .where((g) => g.isNotEmpty)
                          .map(_chip),
                      _badge('FREE • PUBLIC DOMAIN'),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                          ),
                          onPressed: busy ? null : _watch,
                          icon: busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.black))
                              : const Icon(Icons.play_arrow),
                          label: Text(busy ? 'Resolving…' : 'Watch Now',
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: kAccent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                          ),
                          onPressed: busy ? null : _download,
                          icon: const Icon(Icons.download),
                          label: const Text('Download',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Row(children: [
                      const Icon(Icons.error_outline, color: kAccent2, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(_error!,
                              style: const TextStyle(color: kAccent2, fontSize: 13))),
                      TextButton(onPressed: _resolve, child: const Text('Retry')),
                    ]),
                  ],
                  if (movie.description != null) ...[
                    const SizedBox(height: 22),
                    const Text('Synopsis',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white)),
                    const SizedBox(height: 8),
                    Text(movie.description!,
                        style: const TextStyle(
                            color: Color(0xFFCCCCCC), fontSize: 14, height: 1.5)),
                  ],
                  if (_related.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Text('More like this',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white)),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 210,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _related.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (_, i) => SizedBox(
                          width: 120,
                          child: FreePosterCard(
                            movie: _related[i],
                            onTap: () => Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                  builder: (_) =>
                                      FreeMovieDetailScreen(movie: _related[i])),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  RatingsReviews(
                    ref: MediaRef(
                      refId: 'free:${movie.archiveId ?? movie.title}',
                      kind: 'free',
                      title: movie.title,
                      posterUrl: movie.poster,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Streamed & downloadable directly from the Internet Archive / '
                    'open-movie sources. Public domain — free to watch and keep.',
                    style: TextStyle(color: kMuted, fontSize: 12, height: 1.4),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: kSurfaceAlt,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            style: const TextStyle(color: Colors.white, fontSize: 12.5)),
      );

  Widget _badge(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: kAccent.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: kAccent),
        ),
        child: Text(label,
            style: const TextStyle(
                color: kAccent, fontSize: 11, fontWeight: FontWeight.w700)),
      );
}
