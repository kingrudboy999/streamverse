import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme.dart';

/// A slowly zooming/panning backdrop image (the "Ken Burns" effect) that gives
/// detail pages a living, cinematic feel.
class KenBurnsImage extends StatefulWidget {
  final String url;
  final Alignment begin;
  final Alignment end;
  const KenBurnsImage({
    super.key,
    required this.url,
    this.begin = Alignment.topCenter,
    this.end = Alignment.center,
  });

  @override
  State<KenBurnsImage> createState() => _KenBurnsImageState();
}

class _KenBurnsImageState extends State<KenBurnsImage> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 22))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final scale = 1.0 + 0.14 * _c.value;
        final align = Alignment.lerp(widget.begin, widget.end, _c.value)!;
        return Transform.scale(
          scale: scale,
          alignment: align,
          child: child,
        );
      },
      child: CachedNetworkImage(
        imageUrl: widget.url,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorWidget: (_, __, ___) => Container(color: kSurface),
      ),
    );
  }
}
