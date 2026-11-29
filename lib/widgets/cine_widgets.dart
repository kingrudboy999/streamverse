import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../cinemeta.dart';
import '../screens/cinemeta_detail_screen.dart';
import '../theme.dart';

class CineCard extends StatelessWidget {
  final CineItem item;
  final double width;
  const CineCard({super.key, required this.item, this.width = 132});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => CinemetaDetailScreen(item: item)),
      ),
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: item.poster != null
                    ? CachedNetworkImage(
                        imageUrl: item.poster!,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => Container(color: kSurfaceAlt),
                        errorWidget: (_, __, ___) => Container(
                            color: kSurfaceAlt,
                            alignment: Alignment.center,
                            child: const Icon(Icons.movie, color: kMuted)),
                      )
                    : Container(color: kSurfaceAlt),
              ),
            ),
            const SizedBox(height: 6),
            Text(item.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, height: 1.2, color: Colors.white)),
            if (item.cleanYear != null)
              Text(item.cleanYear!, style: const TextStyle(fontSize: 11, color: kMuted)),
          ],
        ),
      ),
    );
  }
}

class CineRow extends StatefulWidget {
  final String title;
  final Future<List<CineItem>> Function() loader;
  const CineRow({super.key, required this.title, required this.loader});

  @override
  State<CineRow> createState() => _CineRowState();
}

class _CineRowState extends State<CineRow> {
  late Future<List<CineItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _safe();
  }

  Future<List<CineItem>> _safe() async {
    try {
      return await widget.loader();
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<CineItem>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(height: 234);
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
              height: 234,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => CineCard(item: items[i]),
              ),
            ),
            const SizedBox(height: 10),
          ],
        );
      },
    );
  }
}
