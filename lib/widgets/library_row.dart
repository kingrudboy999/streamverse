import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../library.dart';
import '../screens/library_detail_screen.dart';
import '../theme.dart';

/// Horizontal row of the owner's uploaded movies. Hides itself when empty.
class LibraryRow extends StatefulWidget {
  final LibraryService service;
  const LibraryRow({super.key, required this.service});

  @override
  State<LibraryRow> createState() => _LibraryRowState();
}

class _LibraryRowState extends State<LibraryRow> {
  late Future<List<LibraryMovie>> _future;

  @override
  void initState() {
    super.initState();
    _future = _safeList();
  }

  Future<List<LibraryMovie>> _safeList() async {
    try {
      return await widget.service.list();
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<LibraryMovie>>(
      future: _future,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const [];
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  Icon(Icons.video_library, color: kAccent, size: 22),
                  SizedBox(width: 8),
                  Text('My Library',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                ],
              ),
            ),
            SizedBox(
              height: 234,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => _LibraryCard(movie: items[i]),
              ),
            ),
            const SizedBox(height: 10),
          ],
        );
      },
    );
  }
}

class _LibraryCard extends StatelessWidget {
  final LibraryMovie movie;
  const _LibraryCard({required this.movie});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => LibraryDetailScreen(movie: movie)),
      ),
      child: SizedBox(
        width: 132,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: movie.posterUrl != null
                    ? CachedNetworkImage(
                        imageUrl: movie.posterUrl!,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => Container(color: kSurfaceAlt),
                        errorWidget: (_, __, ___) => Container(
                          color: kSurfaceAlt,
                          alignment: Alignment.center,
                          child: const Icon(Icons.movie, color: kMuted),
                        ),
                      )
                    : Container(
                        color: kSurfaceAlt,
                        alignment: Alignment.center,
                        child: const Icon(Icons.movie, color: kMuted),
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Text(movie.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, height: 1.2, color: Colors.white)),
            if (movie.year != null)
              Text('${movie.year}', style: const TextStyle(fontSize: 11, color: kMuted)),
          ],
        ),
      ),
    );
  }
}
