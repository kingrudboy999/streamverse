import 'package:flutter/material.dart';

import '../free_movies/custom_catalog.dart';
import '../free_movies/free_movie.dart';
import '../theme.dart';
import 'free_movie_detail_screen.dart';
import 'free_movies_screen.dart';

/// An infinite grid of full movies — loads page after page from the Internet
/// Archive (plus your custom catalogue up top) until there's nothing left.
class EndlessMoviesScreen extends StatefulWidget {
  const EndlessMoviesScreen({super.key});

  @override
  State<EndlessMoviesScreen> createState() => _EndlessMoviesScreenState();
}

class _EndlessMoviesScreenState extends State<EndlessMoviesScreen> {
  final _catalog = FreeMoviesCatalog();
  final _scroll = ScrollController();
  final List<FreeMovie> _items = [];
  final Set<String> _seen = {};
  int _page = 1;
  bool _loading = false;
  bool _done = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _seedCustom();
    _loadMore();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 800) {
        _loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _seedCustom() async {
    try {
      final custom = await CustomCatalog().fetch();
      if (!mounted || custom.isEmpty) return;
      setState(() {
        for (final m in custom) {
          final key = (m.archiveId ?? m.title).toLowerCase();
          if (_seen.add(key)) _items.add(m);
        }
      });
    } catch (_) {}
  }

  Future<void> _loadMore() async {
    if (_loading || _done) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final batch = await _catalog.fetch(page: _page, rows: 30);
      if (!mounted) return;
      setState(() {
        var added = 0;
        for (final m in batch) {
          final key = (m.archiveId ?? m.title).toLowerCase();
          if (_seen.add(key)) {
            _items.add(m);
            added++;
          }
        }
        _page++;
        _loading = false;
        // Archive feeds eventually repeat/empty — stop when a page adds nothing.
        if (batch.isEmpty || (added == 0 && _page > 3)) _done = true;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load more. Tap to retry.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final cols = width >= 1100 ? 6 : width >= 800 ? 5 : width >= 560 ? 4 : 3;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kBackground,
        title: const Text('All Movies', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(12),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                childAspectRatio: 0.56,
                crossAxisSpacing: 10,
                mainAxisSpacing: 14,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, i) => FreePosterCard(
                  movie: _items[i],
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => FreeMovieDetailScreen(movie: _items[i])),
                  ),
                ),
                childCount: _items.length,
              ),
            ),
          ),
          SliverToBoxAdapter(child: _footer()),
        ],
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
        child: Center(child: Text("You've reached the end.", style: TextStyle(color: kMuted))),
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
