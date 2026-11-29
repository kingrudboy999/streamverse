import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../screens/wiki_detail_screen.dart';
import '../theme.dart';
import '../wikimedia.dart';

/// Landscape card for a Wikimedia Commons video (thumbnails are 16:9).
class WikiCard extends StatelessWidget {
  final WikiVideo video;
  const WikiCard({super.key, required this.video});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => WikiDetailScreen(video: video)),
      ),
      child: SizedBox(
        width: 230,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: video.thumbUrl != null
                        ? CachedNetworkImage(
                            imageUrl: video.thumbUrl!,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(color: kSurfaceAlt),
                            errorWidget: (_, __, ___) => Container(
                                color: kSurfaceAlt,
                                alignment: Alignment.center,
                                child: const Icon(Icons.movie, color: kMuted)),
                          )
                        : Container(
                            color: kSurfaceAlt,
                            alignment: Alignment.center,
                            child: const Icon(Icons.movie, color: kMuted)),
                  ),
                ),
                if (video.license != null)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(4)),
                      child: Text(video.license!,
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(video.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, height: 1.2, color: Colors.white)),
            Text(
              [video.qualityLabel, if (video.sizeLabel.isNotEmpty) video.sizeLabel].join('  •  '),
              style: const TextStyle(fontSize: 11, color: kMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Titled row of Wikimedia videos backed by a query. Hides when empty.
class WikiRow extends StatefulWidget {
  final String title;
  final String query;
  final WikimediaService service;
  const WikiRow({super.key, required this.title, required this.query, required this.service});

  @override
  State<WikiRow> createState() => _WikiRowState();
}

class _WikiRowState extends State<WikiRow> {
  late Future<List<WikiVideo>> _future;

  @override
  void initState() {
    super.initState();
    _future = _safe();
  }

  Future<List<WikiVideo>> _safe() async {
    try {
      return await widget.service.search(widget.query, limit: 20);
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<WikiVideo>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(height: 190);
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
              height: 190,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => WikiCard(video: items[i]),
              ),
            ),
            const SizedBox(height: 10),
          ],
        );
      },
    );
  }
}
