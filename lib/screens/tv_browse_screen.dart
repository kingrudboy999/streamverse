import 'package:flutter/material.dart';

import '../theme.dart';
import '../tvmaze.dart';
import '../widgets/tv_widgets.dart';

/// Paginated browse of the full TVmaze show index (250 per page, infinite scroll).
class TvBrowseScreen extends StatefulWidget {
  const TvBrowseScreen({super.key});

  @override
  State<TvBrowseScreen> createState() => _TvBrowseScreenState();
}

class _TvBrowseScreenState extends State<TvBrowseScreen> {
  final _service = TvmazeService();
  final _scroll = ScrollController();
  final List<TvShow> _shows = [];
  int _page = 0;
  bool _loading = false;
  bool _done = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMore();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 600) {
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
    setState(() { _loading = true; _error = null; });
    try {
      final page = await _service.showsPage(_page);
      setState(() {
        if (page.isEmpty) {
          _done = true;
        } else {
          _shows.addAll(page);
          _page++;
        }
      });
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: kBackground, title: const Text('Browse TV Shows')),
      body: _shows.isEmpty && _loading
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
              controller: _scroll,
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.all(16),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 150,
                      childAspectRatio: 0.5,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => TvShowCard(show: _shows[i], width: double.infinity),
                      childCount: _shows.length,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: _error != null
                          ? Text('Error: $_error', style: const TextStyle(color: kMuted))
                          : _done
                              ? const Text('That\'s everything 🎬', style: TextStyle(color: kMuted))
                              : const CircularProgressIndicator(),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
