import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/title_item.dart';
import '../screens/detail_screen.dart';
import '../theme.dart';

/// A tappable poster used inside horizontal rows and search grids.
class PosterCard extends StatelessWidget {
  final TitleItem item;
  final double width;

  const PosterCard({super.key, required this.item, this.width = 132});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DetailScreen(identifier: item.identifier, preview: item),
        ),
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
                child: CachedNetworkImage(
                  imageUrl: item.thumbnailUrl,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => const _Placeholder(),
                  errorWidget: (_, __, ___) => const _Placeholder(icon: Icons.movie),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.2,
                color: Colors.white,
              ),
            ),
            if (item.year != null)
              Text(
                item.year!,
                style: const TextStyle(fontSize: 11, color: kMuted),
              ),
          ],
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  final IconData icon;
  const _Placeholder({this.icon = Icons.image});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: kSurfaceAlt,
      alignment: Alignment.center,
      child: Icon(icon, color: kMuted, size: 28),
    );
  }
}
