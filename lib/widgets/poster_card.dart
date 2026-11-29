import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/title_item.dart';
import '../screens/detail_screen.dart';
import '../theme.dart';

/// A tappable poster (rows + search grids) with a hover/press "preview" scale.
class PosterCard extends StatefulWidget {
  final TitleItem item;
  final double width;

  const PosterCard({super.key, required this.item, this.width = 132});

  @override
  State<PosterCard> createState() => _PosterCardState();
}

class _PosterCardState extends State<PosterCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DetailScreen(identifier: widget.item.identifier, preview: widget.item),
          ),
        ),
        child: SizedBox(
          width: widget.width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedScale(
                scale: _hover ? 1.05 : 1.0,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: _hover
                        ? [BoxShadow(color: kAccent.withValues(alpha: 0.45), blurRadius: 18, spreadRadius: 1)]
                        : const [],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: AspectRatio(
                      aspectRatio: 2 / 3,
                      child: CachedNetworkImage(
                        imageUrl: widget.item.thumbnailUrl,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => const _Placeholder(),
                        errorWidget: (_, __, ___) => const _Placeholder(icon: Icons.movie),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, height: 1.2, color: Colors.white),
              ),
              if (widget.item.year != null)
                Text(widget.item.year!, style: const TextStyle(fontSize: 11, color: kMuted)),
            ],
          ),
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
