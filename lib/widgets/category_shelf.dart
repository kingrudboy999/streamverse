import 'dart:async';
import 'package:flutter/material.dart';

import '../categories.dart';
import '../models/title_item.dart';
import '../screens/genre_browse_screen.dart';
import '../services/archive_service.dart';
import '../theme.dart';
import 'poster_card.dart';

/// A slowly, endlessly auto-scrolling strip of category chips shown right under
/// the hero banner. Tapping a chip reveals that category's movies inline below.
class CategoryShelf extends StatefulWidget {
  const CategoryShelf({super.key});

  @override
  State<CategoryShelf> createState() => _CategoryShelfState();
}

class _CategoryShelfState extends State<CategoryShelf> {
  final _archive = ArchiveService();
  final _scroll = ScrollController();
  Timer? _auto;
  Timer? _resume;

  // Repeat the categories many times so the strip scrolls "forever".
  static const int _loops = 1000;

  MovieCategory _selected = kMovieCategories.first;
  Future<List<TitleItem>>? _future;

  @override
  void initState() {
    super.initState();
    _future = _load(_selected);
    WidgetsBinding.instance.addPostFrameCallback((_) => _startAuto());
  }

  Future<List<TitleItem>> _load(MovieCategory c) =>
      _archive.search(c.query, rows: 18, sort: 'downloads desc');

  void _startAuto() {
    _auto?.cancel();
    _auto = Timer.periodic(const Duration(milliseconds: 30), (_) {
      if (!_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      final next = _scroll.offset + 0.8;
      _scroll.jumpTo(next >= max ? 0 : next);
    });
  }

  // Pause the drift while the user is interacting, then resume.
  void _pauseAuto() {
    _auto?.cancel();
    _resume?.cancel();
    _resume = Timer(const Duration(seconds: 3), _startAuto);
  }

  void _select(MovieCategory c) {
    if (c.name == _selected.name) return;
    setState(() {
      _selected = c;
      _future = _load(c);
    });
  }

  @override
  void dispose() {
    _auto?.cancel();
    _resume?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = kMovieCategories.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Auto-scrolling category strip.
        SizedBox(
          height: 46,
          child: Listener(
            onPointerDown: (_) => _pauseAuto(),
            child: ListView.separated(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: n * _loops,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final c = kMovieCategories[i % n];
                final active = c.name == _selected.name;
                return _chip(c, active);
              },
            ),
          ),
        ),
        // Selected category's movies, inline.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Icon(_selected.icon, color: kAccent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(_selected.name,
                    style: const TextStyle(
                        fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white)),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => GenreBrowseScreen(category: _selected))),
                child: const Text('See all', style: TextStyle(color: kAccent)),
              ),
            ],
          ),
        ),
        _movies(),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _chip(MovieCategory c, bool active) {
    return GestureDetector(
      onTap: () => _select(c),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: active ? kAccent : kSurfaceAlt,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: active ? kAccent : Colors.white10),
        ),
        child: Row(
          children: [
            Icon(c.icon, size: 15, color: active ? Colors.white : kMuted),
            const SizedBox(width: 6),
            Text(c.name,
                style: TextStyle(
                    color: active ? Colors.white : Colors.white70,
                    fontWeight: FontWeight.w700,
                    fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _movies() {
    return SizedBox(
      height: 234,
      child: FutureBuilder<List<TitleItem>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
                child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: kAccent)));
          }
          final items = snap.data ?? const [];
          if (items.isEmpty) {
            return const Center(
                child: Text('No titles in this category right now.',
                    style: TextStyle(color: kMuted)));
          }
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => PosterCard(item: items[i]),
          );
        },
      ),
    );
  }
}
