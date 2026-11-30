import 'package:flutter/material.dart';

import '../downloads/download_actions.dart';
import '../free_movies/free_movie.dart';
import '../personalization.dart';
import '../share.dart';
import '../theme.dart';
import '../widgets/inline_player.dart';
import '../widgets/ratings_reviews.dart';
import 'downloads_screen.dart';
import 'free_movies_screen.dart';

/// MovieBox-style detail page: an inline preview player on top (plays in place,
/// expand for full screen), compact metadata + action pills, synopsis, related
/// grid, and ratings/comments. Backed by the existing resolve/download logic.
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
      final list = await _catalog.fetchCategory(_categoryFor(movie.category), rows: 18);
      if (!mounted) return;
      setState(() => _related = list.where((m) => m.title != movie.title).take(12).toList());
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
      if (mounted) setState(() {
        _error = 'Could not find a playable file for this title.';
        _resolving = false;
      });
      return null;
    }
  }

  Future<void> _download() async {
    final s = _source ?? await _resolve();
    if (s == null || !mounted) return;
    await startDownload(context, s.downloadUrl, s.fileName, poster: movie.poster);
  }

  /// Strip raw URLs / IMDb links from the synopsis.
  String _cleanDesc(String s) => s
      .replaceAll(RegExp(r'https?:\/\/\S+', caseSensitive: false), '')
      .replaceAll(RegExp(r'\b(imdb|www)\.\S+', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  MediaRef get _ref => MediaRef(
        refId: 'free:${movie.archiveId ?? movie.title}',
        kind: 'free',
        title: movie.title,
        posterUrl: movie.poster,
      );

  @override
  Widget build(BuildContext context) {
    final desc = movie.description == null ? '' : _cleanDesc(movie.description!);
    return Scaffold(
      backgroundColor: kBackground,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: Text(movie.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Share',
            icon: const Icon(Icons.share_outlined),
            onPressed: () => shareLink(context, title: movie.title, archiveId: movie.archiveId),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Inline preview player (plays in place; expand for full screen).
          InlinePlayer(
            streamUrl: _source?.streamUrl,
            title: movie.title,
            poster: movie.posterDisplay,
            downloadLink: _source?.downloadUrl,
            qualities: _source?.qualities ?? const [],
            subtitleUrl: _source?.subtitleUrl,
            trackKind: 'movie',
            resolving: _resolving,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(movie.title,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  if (movie.year.isNotEmpty) _chip(movie.year),
                  ...movie.genre.split(',').map((g) => g.trim()).where((g) => g.isNotEmpty).map(_chip),
                  _badge('FREE • HD'),
                ]),
                const SizedBox(height: 14),
                // Action pills (MovieBox style).
                Row(children: [
                  _AddToListPill(refBuilder: () => _ref),
                  const SizedBox(width: 10),
                  _pill(Icons.ios_share, 'Share',
                      () => shareLink(context, title: movie.title, archiveId: movie.archiveId)),
                  const SizedBox(width: 10),
                  _pill(Icons.download_outlined, 'Download', _download),
                  const SizedBox(width: 10),
                  _pill(Icons.folder_open_outlined, 'Downloads',
                      () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const DownloadsScreen()))),
                ]),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Row(children: [
                    const Icon(Icons.error_outline, color: kAccent2, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_error!, style: const TextStyle(color: kAccent2, fontSize: 13))),
                    TextButton(onPressed: _resolve, child: const Text('Retry')),
                  ]),
                ],
                if (desc.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const Text('Synopsis',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
                  const SizedBox(height: 8),
                  Text(desc, style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 14, height: 1.5)),
                ],
                if (_related.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  const Text('For you',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      childAspectRatio: 0.62,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: _related.length,
                    itemBuilder: (_, i) => FreePosterCard(
                      movie: _related[i],
                      onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute(
                          builder: (_) => FreeMovieDetailScreen(movie: _related[i]))),
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                RatingsReviews(ref: _ref),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(IconData icon, String label, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: kSurfaceAlt, borderRadius: BorderRadius.circular(20)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(height: 3),
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 10.5)),
          ]),
        ),
      );

  Widget _chip(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: kSurfaceAlt, borderRadius: BorderRadius.circular(20)),
        child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12.5)),
      );

  Widget _badge(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: kAccent.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: kAccent),
        ),
        child: Text(label,
            style: const TextStyle(color: kAccent, fontSize: 11, fontWeight: FontWeight.w700)),
      );
}

/// "Add to list" pill backed by the existing watchlist toggle.
class _AddToListPill extends StatefulWidget {
  final MediaRef Function() refBuilder;
  const _AddToListPill({required this.refBuilder});
  @override
  State<_AddToListPill> createState() => _AddToListPillState();
}

class _AddToListPillState extends State<_AddToListPill> {
  final _svc = PersonalizationService();
  bool _in = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_svc.isSignedIn) return;
    try {
      final v = await _svc.contains(kWatchlist, widget.refBuilder().refId);
      if (mounted) setState(() => _in = v);
    } catch (_) {}
  }

  Future<void> _toggle() async {
    if (!_svc.isSignedIn) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in to use your list.')));
      return;
    }
    try {
      final now = await _svc.toggle(kWatchlist, widget.refBuilder());
      if (mounted) setState(() => _in = now);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: _toggle,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: kSurfaceAlt, borderRadius: BorderRadius.circular(20)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(_in ? Icons.check : Icons.add, color: _in ? kAccent : Colors.white, size: 20),
            const SizedBox(height: 3),
            Text(_in ? 'In list' : 'Add to list',
                style: const TextStyle(color: Colors.white, fontSize: 10.5)),
          ]),
        ),
      );
}
