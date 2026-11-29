import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/title_item.dart';
import '../screens/detail_screen.dart';
import '../services/archive_service.dart';
import '../theme.dart';

/// Large hero banner at the top of the home screen.
class FeaturedBanner extends StatefulWidget {
  final ArchiveService service;
  const FeaturedBanner({super.key, required this.service});

  @override
  State<FeaturedBanner> createState() => _FeaturedBannerState();
}

class _FeaturedBannerState extends State<FeaturedBanner> {
  late Future<TitleItem?> _future;

  @override
  void initState() {
    super.initState();
    _future = _loadFeatured();
  }

  Future<TitleItem?> _loadFeatured() async {
    final results = await widget.service.search(
      'collection:(feature_films) AND mediatype:(movies)',
      rows: 12,
    );
    for (final item in results) {
      if ((item.description ?? '').length > 60) return item;
    }
    return results.isNotEmpty ? results.first : null;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<TitleItem?>(
      future: _future,
      builder: (context, snapshot) {
        final item = snapshot.data;
        final height = MediaQuery.of(context).size.height * 0.56;
        return SizedBox(
          height: height.clamp(360, 560),
          child: item == null
              ? Container(color: kSurface)
              : _banner(context, item),
        );
      },
    );
  }

  Widget _banner(BuildContext context, TitleItem item) {
    return Stack(
      fit: StackFit.expand,
      children: [
        CachedNetworkImage(
          imageUrl: item.thumbnailUrl,
          fit: BoxFit.cover,
          errorWidget: (_, __, ___) => Container(color: kSurface),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.black87, kBackground],
              stops: [0.25, 0.8, 1.0],
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 28,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  height: 1.1,
                ),
              ),
              if (item.description != null) ...[
                const SizedBox(height: 10),
                Text(
                  item.description!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFFDADADA), fontSize: 13.5, height: 1.35),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
                    ),
                    onPressed: () => _open(context, item),
                    icon: const Icon(Icons.play_arrow, size: 24),
                    label: const Text('Play', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white24,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                    ),
                    onPressed: () => _open(context, item),
                    icon: const Icon(Icons.info_outline, size: 22),
                    label: const Text('More Info'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _open(BuildContext context, TitleItem item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailScreen(identifier: item.identifier, preview: item),
      ),
    );
  }
}
