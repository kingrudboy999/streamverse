import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../data_saver.dart';
import '../free_movies/custom_catalog.dart';
import '../free_movies/free_movie.dart';
import '../screens/free_movie_detail_screen.dart';
import '../theme.dart';

/// One entry in the hero carousel.
class BannerItem {
  final String title;
  final String poster;
  final String badge;
  final String? subtitle;
  final Future<String?> Function() resolvePreview;
  final void Function(BuildContext context) open;
  const BannerItem({
    required this.title,
    required this.poster,
    required this.badge,
    required this.resolvePreview,
    required this.open,
    this.subtitle,
  });
}

/// Infinite full-movie hero: mixes your custom catalogue + public-domain
/// classics, auto-plays the real .mp4 muted, holds each 20s, and opens the
/// full-movie Watch/Download page.
class HeroCarousel extends StatefulWidget {
  const HeroCarousel({super.key});

  @override
  State<HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<HeroCarousel> {
  static const int _origin = 100000;
  final _controller = PageController(initialPage: _origin);
  final _catalog = FreeMoviesCatalog();
  Timer? _timer;
  List<BannerItem> _items = const [];
  int _page = _origin;
  bool _loaded = false;
  bool _muted = true;

  @override
  void initState() {
    super.initState();
    _items = _seedItems();
    _loaded = true;
    _startTimer();
    _load();
  }

  String _mapBadge(String genre) {
    final g = genre.toLowerCase();
    if (g.contains('anime')) return 'ANIME';
    if (g.contains('chinese')) return 'CHINESE';
    if (g.contains('korean')) return 'KOREAN';
    if (g.contains('horror') || g.contains('thriller')) return 'THRILLER';
    if (g.contains('sci')) return 'SCI-FI';
    if (g.contains('animation')) return 'ANIMATION';
    if (g.contains('comedy')) return 'COMEDY';
    if (g.contains('drama')) return 'DRAMA';
    return 'FREE MOVIE';
  }

  BannerItem _fromFree(FreeMovie m) => BannerItem(
        title: m.title,
        poster: m.posterDisplay,
        badge: _mapBadge(m.genre),
        subtitle: [m.year, m.genre].where((e) => e.isNotEmpty).join('  •  '),
        resolvePreview: () async {
          try {
            final s = await _catalog.resolve(m);
            return s.streamUrl;
          } catch (_) {
            return null;
          }
        },
        open: (context) => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => FreeMovieDetailScreen(movie: m)),
        ),
      );

  List<BannerItem> _seedItems() {
    // Round-robin interleave across categories so Anime / Chinese / Korean
    // slides appear early and keep recurring in the endless loop — not buried
    // behind all the general movies.
    final lists = [
      FreeMoviesCatalog.featured,
      FreeMoviesCatalog.featuredAnime,
      FreeMoviesCatalog.featuredChinese,
      FreeMoviesCatalog.featuredKorean,
    ].map((l) => l.where((m) => m.poster.isNotEmpty).toList()).toList();

    final out = <FreeMovie>[];
    var i = 0;
    var added = true;
    while (added) {
      added = false;
      for (final l in lists) {
        if (i < l.length) {
          out.add(l[i]);
          added = true;
        }
      }
      i++;
    }
    return out.map(_fromFree).toList();
  }

  Future<void> _load() async {
    try {
      final custom = await CustomCatalog().fetch();
      if (custom.isEmpty || !mounted) return;
      // Custom titles lead the hero.
      final items = [
        ...custom.where((m) => m.poster.isNotEmpty).map(_fromFree),
        ..._seedItems(),
      ];
      setState(() => _items = items);
    } catch (_) {}
  }

  void _startTimer() {
    if (_timer != null) return;
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted || !_controller.hasClients) return;
      _controller.nextPage(
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  double _heroHeight(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final wide = size.width >= 800;
    final h = size.height * (wide ? 0.62 : 0.52);
    return h.clamp(360.0, wide ? 560.0 : 460.0);
  }

  @override
  Widget build(BuildContext context) {
    final height = _heroHeight(context);
    if (!_loaded || _items.isEmpty) {
      return SizedBox(height: height, child: Container(color: kSurface));
    }
    final count = _items.length;
    final activeIndex = _page % count;

    return SizedBox(
      height: height,
      child: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) {
              final idx = i % count;
              return _HeroSlide(
                item: _items[idx],
                isActive: idx == activeIndex,
                muted: _muted,
              );
            },
          ),
          Positioned(
            top: 12,
            right: 12,
            child: _RoundIconButton(
              icon: _muted ? Icons.volume_off : Icons.volume_up,
              onTap: () => setState(() => _muted = !_muted),
            ),
          ),
          Positioned(
            bottom: 14,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(count > 7 ? 7 : count, (i) {
                final base = (activeIndex ~/ 7) * 7;
                final slot = base + i;
                if (slot >= count) return const SizedBox.shrink();
                final active = slot == activeIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: active ? 22 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: active ? kAccent : Colors.white38,
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _RoundIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black38,
      shape: const CircleBorder(side: BorderSide(color: Colors.white24)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

/// One hero slide — plays the real full-movie .mp4 muted while active, else a
/// Ken-Burns poster.
class _HeroSlide extends StatefulWidget {
  final BannerItem item;
  final bool isActive;
  final bool muted;
  const _HeroSlide({required this.item, required this.isActive, required this.muted});

  @override
  State<_HeroSlide> createState() => _HeroSlideState();
}

class _HeroSlideState extends State<_HeroSlide> {
  VideoPlayerController? _video;
  bool _ready = false;
  bool _resolving = false;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) _startPreview();
  }

  @override
  void didUpdateWidget(_HeroSlide old) {
    super.didUpdateWidget(old);
    final itemChanged = old.item.poster != widget.item.poster ||
        old.item.title != widget.item.title;
    if (!widget.isActive && old.isActive) {
      _stopPreview();
    } else if (widget.isActive && (!old.isActive || itemChanged)) {
      if (itemChanged) _stopPreview();
      _startPreview();
    }
    if (widget.muted != old.muted && _video != null) {
      _video!.setVolume(widget.muted ? 0 : 1);
    }
  }

  Future<void> _startPreview() async {
    if (_resolving || _video != null) return;
    if (DataSaver.instance.enabled.value) return; // data saver → poster only
    _resolving = true;
    final url = await widget.item.resolvePreview();
    if (!mounted || !widget.isActive || url == null || url.isEmpty) {
      _resolving = false;
      return;
    }
    final c = VideoPlayerController.networkUrl(Uri.parse(url));
    try {
      await c.initialize();
      if (!mounted || !widget.isActive) {
        await c.dispose();
        _resolving = false;
        return;
      }
      await c.setVolume(widget.muted ? 0 : 1);
      await c.setLooping(true);
      await c.play();
      setState(() {
        _video = c;
        _ready = true;
      });
    } catch (_) {
      await c.dispose();
    } finally {
      _resolving = false;
    }
  }

  Future<void> _stopPreview() async {
    final c = _video;
    _video = null;
    _ready = false;
    _resolving = false;
    if (mounted) setState(() {});
    await c?.dispose();
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return GestureDetector(
      onTap: () => item.open(context),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _KenBurns(imageUrl: item.poster, animate: !_ready),
          AnimatedOpacity(
            opacity: _ready && _video != null ? 1 : 0,
            duration: const Duration(milliseconds: 450),
            child: _video != null && _video!.value.isInitialized
                ? FittedBox(
                    fit: BoxFit.cover,
                    clipBehavior: Clip.hardEdge,
                    child: SizedBox(
                      width: _video!.value.size.width,
                      height: _video!.value.size.height,
                      child: VideoPlayer(_video!),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black26, Colors.black87, kBackground],
                stops: [0.2, 0.75, 1.0],
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 34,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                      color: kAccent, borderRadius: BorderRadius.circular(4)),
                  child: Text(item.badge,
                      style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: Colors.white)),
                ),
                const SizedBox(height: 10),
                Text(item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.1)),
                if (item.subtitle != null && item.subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(item.subtitle!,
                      style: const TextStyle(color: Color(0xFFDADADA), fontSize: 13)),
                ],
                const SizedBox(height: 16),
                Row(children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
                    ),
                    onPressed: () => item.open(context),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Watch',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white24,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                    ),
                    onPressed: () => item.open(context),
                    icon: const Icon(Icons.info_outline, size: 20),
                    label: const Text('More Info'),
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KenBurns extends StatefulWidget {
  final String imageUrl;
  final bool animate;
  const _KenBurns({required this.imageUrl, required this.animate});

  @override
  State<_KenBurns> createState() => _KenBurnsState();
}

class _KenBurnsState extends State<_KenBurns> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = CachedNetworkImage(
      imageUrl: widget.imageUrl,
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      placeholder: (_, __) => Container(color: kSurface),
      errorWidget: (_, __, ___) => Container(color: kSurface),
    );
    if (!widget.animate) return image;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = Curves.easeInOut.transform(_c.value);
        return Transform.scale(
          scale: 1.0 + 0.12 * t,
          alignment: Alignment(0, -0.3 + 0.2 * t),
          child: child,
        );
      },
      child: image,
    );
  }
}
