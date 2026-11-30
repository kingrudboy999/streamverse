import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../anime/anime_models.dart';
import '../screens/anime_title_detail_screen.dart';
import '../theme.dart';

/// Poster card for a unified [AnimeTitle].
class AnimeTitleCard extends StatelessWidget {
  final AnimeTitle anime;
  final double width;
  const AnimeTitleCard({super.key, required this.anime, this.width = 134});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => AnimeTitleDetailScreen(anime: anime)),
      ),
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: AspectRatio(
                  aspectRatio: 2 / 3,
                  child: (anime.posterUrl ?? '').isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: anime.posterUrl!,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(color: kSurfaceAlt),
                          errorWidget: (_, __, ___) => const ColoredBox(
                              color: kSurfaceAlt,
                              child: Icon(Icons.animation, color: kMuted)),
                        )
                      : const ColoredBox(
                          color: kSurfaceAlt, child: Icon(Icons.animation, color: kMuted)),
                ),
              ),
              if (anime.score != null)
                Positioned(
                  top: 6,
                  left: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(4)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.star, size: 11, color: kAccent2),
                      const SizedBox(width: 2),
                      Text(anime.score!.toStringAsFixed(1),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ),
              if (anime.maybePlayable)
                Positioned(
                  bottom: 6,
                  right: 6,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(color: kAccent, shape: BoxShape.circle),
                    child: const Icon(Icons.play_arrow, size: 14, color: Colors.white),
                  ),
                ),
            ]),
            const SizedBox(height: 6),
            Text(anime.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, height: 1.2, color: Colors.white)),
          ],
        ),
      ),
    );
  }
}

/// A titled horizontal row backed by a lazy loader of [AnimeTitle]s. Hides
/// itself when empty; shows a skeleton while loading.
class AnimeTitleRow extends StatefulWidget {
  final String title;
  final Future<List<AnimeTitle>> Function() loader;
  const AnimeTitleRow({super.key, required this.title, required this.loader});

  @override
  State<AnimeTitleRow> createState() => _AnimeTitleRowState();
}

class _AnimeTitleRowState extends State<AnimeTitleRow>
    with AutomaticKeepAliveClientMixin {
  late Future<List<AnimeTitle>> _future;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _future = _safe();
  }

  Future<List<AnimeTitle>> _safe() async {
    try {
      return await widget.loader();
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FutureBuilder<List<AnimeTitle>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return _skeleton();
        final items = snap.data ?? const [];
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Text(widget.title,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
            ),
            SizedBox(
              height: 238,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => AnimeTitleCard(anime: items[i]),
              ),
            ),
            const SizedBox(height: 10),
          ],
        );
      },
    );
  }

  Widget _skeleton() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Container(height: 18, width: 160, color: kSurfaceAlt),
          ),
          SizedBox(
            height: 238,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: 5,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, __) => ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                    width: 134,
                    height: 201,
                    color: kSurfaceAlt),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      );
}
