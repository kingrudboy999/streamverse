import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../free_movies/free_movie.dart';
import '../itunes.dart';
import '../jikan.dart';
import '../screens/anime_detail_screen.dart';
import '../screens/current_detail_screen.dart';
import '../screens/free_movie_detail_screen.dart';
import '../theme.dart';

/// A single entry in the hero carousel, normalised across providers so movies
/// and anime can be interleaved into one infinite strip.
class BannerItem {
  final String title;
  final String poster;
  final String badge;
  final String? subtitle;

  /// Lazily resolves a short, legal preview clip (muted autoplay) — or null
  /// when only a poster is available (then the slide uses a slow Ken-Burns pan).
  final Future<String?> Function() resolvePreview;

  /// Opens the correct detail screen for this item.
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

/// An endlessly-scrolling hero banner. It auto-advances forever (true infinite
/// scroll), mixes genres (action / drama / horror / sci-fi / comedy / anime),
/// and the active slide plays a muted preview automatically — no tap required.
class HeroCarousel extends StatefulWidget {
  final ItunesService itunes;
  final JikanService jikan;
  const HeroCarousel({super.key, required this.itunes, required this.jikan});

  @override
  State<HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<HeroCarousel> {
  // Start far from zero so the user can swipe backwards too.
  static const int _origin = 100000;
  final _controller = PageController(initialPage: _origin);
  Timer? _timer;
  List<BannerItem> _items = const [];
  int _page = _origin;
  bool _loaded = false;
  bool _muted = true;

  @override
  void initState() {
    super.initState();
    // Seed instantly from the verified free catalogue so the banner is NEVER
    // blank — even with no network. Richer provider content swaps in later.
    _items = _seedItems();
    _loaded = true;
    _startTimer();
    _load();
  }

  List<BannerItem> _seedItems() => [
        ...FreeMoviesCatalog.featured,
        ...FreeMoviesCatalog.featuredAnime,
      ].where((m) => m.poster.isNotEmpty).map(_fromFree).toList();

  void _startTimer() {
    if (_timer != null) return;
    // Hold each slide 20s (preview looping) before advancing — loops forever.
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted || !_controller.hasClients) return;
      _controller.nextPage(
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeInOut,
      );
    });
  }

  String _mapBadge(String? genre) {
    final g = (genre ?? '').toLowerCase();
    if (g.contains('action') || g.contains('adventure')) return 'ACTION';
    if (g.contains('sci') || g.contains('fantasy')) return 'SCI-FI';
    if (g.contains('horror') || g.contains('thriller')) return 'THRILLER';
    if (g.contains('romance')) return 'ROMANCE';
    if (g.contains('drama')) return 'DRAMA';
    if (g.contains('comedy')) return 'COMEDY';
    if (g.contains('crime')) return 'CRIME';
    return genre == null ? 'FEATURED' : genre.toUpperCase();
  }

  BannerItem _fromMovie(CurrentMovie m) {
    return BannerItem(
      title: m.title,
      poster: m.posterUrl,
      badge: _mapBadge(m.genre),
      subtitle: [m.year, m.genre].where((e) => e != null).join('  •  '),
      resolvePreview: () async {
        try {
          final d = await widget.itunes.lookup(m.id);
          return d.trailerUrl;
        } catch (_) {
          return null;
        }
      },
      open: (context) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => CurrentDetailScreen(movie: m)),
      ),
    );
  }

  BannerItem _fromAnime(Anime a) {
    return BannerItem(
      title: a.title,
      poster: a.imageUrl ?? '',
      badge: 'ANIME',
      subtitle: [a.year, a.genres.isNotEmpty ? a.genres.first : null]
          .where((e) => e != null)
          .join('  •  '),
      // Jikan only exposes YouTube trailers, which video_player can't take —
      // these slides animate the poster instead.
      resolvePreview: () async => null,
      open: (context) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => AnimeDetailScreen(anime: a)),
      ),
    );
  }

  /// Round-robin several lists so consecutive slides are different genres.
  List<BannerItem> _interleave(List<List<BannerItem>> lists) {
    final out = <BannerItem>[];
    var added = true;
    for (var i = 0; added; i++) {
      added = false;
      for (final l in lists) {
        if (i < l.length) {
          out.add(l[i]);
          added = true;
        }
      }
    }
    return out;
  }

  // Each source is isolated: one failing feed must never empty the whole banner.
  Future<List<CurrentMovie>> _safeFeed(int? genre) async {
    try {
      return await widget.itunes.feed(genre: genre, limit: 10);
    } catch (_) {
      return const [];
    }
  }

  Future<List<Anime>> _safeAnime() async {
    try {
      return await widget.jikan.top();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _load() async {
    List<BannerItem> items = const [];
    try {
      final results = await Future.wait([
        _safeFeed(4401), // Action & Adventure
        _safeFeed(4406), // Drama / romance
        _safeFeed(4408), // Horror / thriller
        _safeFeed(4413), // Sci-Fi & Fantasy
        _safeFeed(4404), // Comedy
      ]);
      final anime = await _safeAnime();

      List<BannerItem> pick<T>(List<T> list, BannerItem Function(T) map, int n) =>
          list.take(n).map(map).where((b) => b.poster.isNotEmpty).toList();

      final lanes = <List<BannerItem>>[
        for (final r in results) pick(r, _fromMovie, 3),
        pick(anime, _fromAnime, 3),
      ];
      items = _interleave(lanes);
    } catch (_) {
      items = const [];
    }

    // Only swap in the richer provider content if we actually got some;
    // otherwise keep the instant free-catalogue seed from initState.
    if (!mounted || items.isEmpty) return;
    setState(() => _items = items);
    _startTimer();
  }

  BannerItem _fromFree(FreeMovie m) {
    return BannerItem(
      title: m.title,
      poster: m.posterDisplay,
      badge: _mapBadge(m.genre.split(',').first),
      subtitle: [m.year, m.genre].where((e) => e.isNotEmpty).join('  •  '),
      resolvePreview: () async => null, // poster Ken-Burns; no trailer clip
      open: (context) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => FreeMovieDetailScreen(movie: m)),
      ),
    );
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
    if (!_loaded) {
      return SizedBox(height: height, child: Container(color: kSurface));
    }
    if (_items.isEmpty) return const SizedBox.shrink();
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
          // Mute / unmute the autoplaying preview.
          Positioned(
            top: 12,
            right: 12,
            child: _RoundIconButton(
              icon: _muted ? Icons.volume_off : Icons.volume_up,
              onTap: () => setState(() => _muted = !_muted),
            ),
          ),
          // Page indicators (windowed, since the strip is infinite).
          Positioned(
            bottom: 14,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(count > 7 ? 7 : count, (i) {
                final base = (activeIndex ~/ 7) * 7;
                final slot = base + i;
                final active = slot == activeIndex;
                if (slot >= count) return const SizedBox.shrink();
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

/// One hero slide. When active it resolves + plays a muted looping preview;
/// otherwise (or while loading, or for poster-only items) it shows the poster
/// with a slow Ken-Burns zoom so there is always motion on screen.
class _HeroSlide extends StatefulWidget {
  final BannerItem item;
  final bool isActive;
  final bool muted;
  const _HeroSlide({
    required this.item,
    required this.isActive,
    required this.muted,
  });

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
    // The movie backing this slide can change when the banner swaps its seed
    // for the real current-movie data — restart the preview for the new title.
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
          // Poster (Ken-Burns pan) underneath the preview.
          _KenBurns(imageUrl: item.poster, animate: !_ready),
          // Preview video, crossfaded in once it's ready.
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
                    color: kAccent,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    item.badge,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.1,
                  ),
                ),
                if (item.subtitle != null && item.subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    item.subtitle!,
                    style: const TextStyle(color: Color(0xFFDADADA), fontSize: 13),
                  ),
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

/// Slow zoom/pan on a poster so the hero always has motion, even with no video.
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
