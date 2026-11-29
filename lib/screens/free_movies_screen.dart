import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../free_movies/free_movie.dart';
import '../theme.dart';
import 'free_movie_detail_screen.dart';
import 'search_screen.dart';

/// Free Movies catalog: a hardcoded featured set of instantly-playable
/// public-domain titles, followed by a live, key-less Internet Archive feed
/// of hundreds more downloadable MP4 movies.
class FreeMoviesScreen extends StatefulWidget {
  const FreeMoviesScreen({super.key});

  @override
  State<FreeMoviesScreen> createState() => _FreeMoviesScreenState();
}

class _FreeMoviesScreenState extends State<FreeMoviesScreen> {
  final _catalog = FreeMoviesCatalog();
  final _scroll = ScrollController();
  final List<FreeMovie> _dynamic = [];
  int _page = 1;
  bool _loading = false;
  bool _done = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMore();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 600) {
        _loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadMore() async {
    if (_loading || _done) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final batch = await _catalog.fetch(page: _page, rows: 40);
      if (!mounted) return;
      setState(() {
        _dynamic.addAll(batch);
        _page++;
        _loading = false;
        if (batch.isEmpty) _done = true;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load more titles. Tap to retry.';
        });
      }
    }
  }

  void _open(FreeMovie m) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => FreeMovieDetailScreen(movie: m)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final cols = width >= 1100
        ? 6
        : width >= 800
            ? 5
            : width >= 560
                ? 4
                : 3;
    final featured = FreeMoviesCatalog.featured;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Free Movies',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SearchScreen()),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          _header('Featured', Icons.star, 'Instant playback & download'),
          _grid(featured, cols),
          _header('All Free Movies', Icons.movie_filter,
              'Hundreds of downloadable public-domain titles'),
          _grid(_dynamic, cols),
          SliverToBoxAdapter(child: _footer()),
        ],
      ),
    );
  }

  Widget _header(String title, IconData icon, String subtitle) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, color: kAccent, size: 22),
              const SizedBox(width: 8),
              Text(title,
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
            ]),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.only(left: 30),
              child: Text(subtitle,
                  style: const TextStyle(color: kMuted, fontSize: 12.5)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _grid(List<FreeMovie> items, int cols) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          childAspectRatio: 0.56,
          crossAxisSpacing: 10,
          mainAxisSpacing: 14,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, i) => _PosterCard(movie: items[i], onTap: () => _open(items[i])),
          childCount: items.length,
        ),
      ),
    );
  }

  Widget _footer() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: TextButton.icon(
            onPressed: _loadMore,
            icon: const Icon(Icons.refresh, color: kAccent),
            label: Text(_error!, style: const TextStyle(color: kMuted)),
          ),
        ),
      );
    }
    if (_done) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: Text("That's everything for now.",
              style: TextStyle(color: kMuted)),
        ),
      );
    }
    return const Padding(
      padding: EdgeInsets.all(24),
      child: Center(
          child: SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: kAccent))),
    );
  }
}

class _PosterCard extends StatelessWidget {
  final FreeMovie movie;
  final VoidCallback onTap;
  const _PosterCard({required this.movie, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: movie.posterDisplay,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Container(color: kSurfaceAlt),
                    errorWidget: (_, __, ___) => Container(
                      color: kSurfaceAlt,
                      alignment: Alignment.center,
                      child: const Icon(Icons.movie, color: kMuted),
                    ),
                  ),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: kAccent,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text('FREE',
                          style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 0.5)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(movie.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12.5, height: 1.2, color: Colors.white)),
          if (movie.year.isNotEmpty)
            Text(movie.year,
                style: const TextStyle(fontSize: 11, color: kMuted)),
        ],
      ),
    );
  }
}
