import 'package:flutter/material.dart';

import '../models/title_item.dart';
import '../services/archive_service.dart';
import '../theme.dart';
import '../widgets/poster_card.dart';

/// Search across the Internet Archive movie & TV catalogue.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _service = ArchiveService();
  final _controller = TextEditingController();
  Future<List<TitleItem>>? _future;
  String _lastQuery = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _run(String raw) {
    final query = raw.trim();
    if (query.isEmpty) return;
    setState(() {
      _lastQuery = query;
      _future = _service.search(
        '($query) AND mediatype:(movies)',
        rows: 40,
        sort: 'downloads desc',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kBackground,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: _run,
          decoration: const InputDecoration(
            hintText: 'Search movies & shows',
            hintStyle: TextStyle(color: kMuted),
            border: InputBorder.none,
          ),
          style: const TextStyle(fontSize: 18, color: Colors.white),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => _run(_controller.text),
          ),
        ],
      ),
      body: _future == null ? _empty() : _results(),
    );
  }

  Widget _empty() => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Find any public-domain movie or classic TV show.',
            textAlign: TextAlign.center,
            style: TextStyle(color: kMuted, fontSize: 15),
          ),
        ),
      );

  Widget _results() {
    return FutureBuilder<List<TitleItem>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data ?? const [];
        if (items.isEmpty) {
          return Center(
            child: Text('No results for "$_lastQuery".',
                style: const TextStyle(color: kMuted)),
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 150,
            childAspectRatio: 0.52,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: items.length,
          itemBuilder: (_, i) => PosterCard(item: items[i], width: double.infinity),
        );
      },
    );
  }
}
