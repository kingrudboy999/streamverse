import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../screens/tv_detail_screen.dart';
import '../theme.dart';
import '../tvmaze.dart';

class TvShowCard extends StatelessWidget {
  final TvShow show;
  final double width;
  const TvShowCard({super.key, required this.show, this.width = 132});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => TvDetailScreen(show: show)),
      ),
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: AspectRatio(
                    aspectRatio: 2 / 3,
                    child: show.imageMedium != null
                        ? CachedNetworkImage(
                            imageUrl: show.imageMedium!,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(color: kSurfaceAlt),
                            errorWidget: (_, __, ___) => Container(
                                color: kSurfaceAlt,
                                alignment: Alignment.center,
                                child: const Icon(Icons.tv, color: kMuted)),
                          )
                        : Container(
                            color: kSurfaceAlt,
                            alignment: Alignment.center,
                            child: const Icon(Icons.tv, color: kMuted)),
                  ),
                ),
                if (show.rating != null)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.star, size: 11, color: kAccent),
                        const SizedBox(width: 2),
                        Text(show.rating!.toStringAsFixed(1),
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(show.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, height: 1.2, color: Colors.white)),
            if (show.year != null)
              Text(show.year!, style: const TextStyle(fontSize: 11, color: kMuted)),
          ],
        ),
      ),
    );
  }
}

/// Titled row of TV shows backed by a future.
class TvShowRow extends StatefulWidget {
  final String title;
  final Future<List<TvShow>> Function() loader;
  const TvShowRow({super.key, required this.title, required this.loader});

  @override
  State<TvShowRow> createState() => _TvShowRowState();
}

class _TvShowRowState extends State<TvShowRow> {
  late Future<List<TvShow>> _future;

  @override
  void initState() {
    super.initState();
    _future = _safe();
  }

  Future<List<TvShow>> _safe() async {
    try {
      return await widget.loader();
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<TvShow>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(height: 250);
        }
        final items = snapshot.data ?? const [];
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: Text(widget.title,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
            ),
            SizedBox(
              height: 250,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => TvShowCard(show: items[i]),
              ),
            ),
            const SizedBox(height: 10),
          ],
        );
      },
    );
  }
}
