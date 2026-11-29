import 'package:flutter/material.dart';

import '../categories.dart';
import '../models/title_item.dart';
import '../services/archive_service.dart';
import '../theme.dart';
import '../widgets/poster_card.dart';

/// Paginated, full-movie browse of a single genre/category (Internet Archive).
class GenreBrowseScreen extends StatefulWidget {
  final MovieCategory category;
  const GenreBrowseScreen({super.key, required this.category});

  @override
  State<GenreBrowseScreen> createState() => _GenreBrowseScreenState();
}

class _GenreBrowseScreenState extends State<GenreBrowseScreen> {
  final _archive = ArchiveService();
  final _scroll = ScrollController();
  final List<TitleItem> _items = [];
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
      final batch = await _archive.search(widget.category.query,
          rows: 30, page: _page, sort: 'downloads desc');
      if (!mounted) return;
      setState(() {
        _items.addAll(batch);
        _page++;
        _loading = false;
        if (batch.isEmpty) _done = true;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load. Tap to retry.';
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
        title: Text(widget.category.name,
            style: const TextStyle(fontWeight: FontWeight.w800)),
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
                (context, i) => PosterCard(item: _items[i], width: double.infinity),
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
    if (_done && _items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: Text('Nothing here yet.', style: TextStyle(color: kMuted))),
      );
    }
    if (_done) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text("That's everything.", style: TextStyle(color: kMuted))),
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
