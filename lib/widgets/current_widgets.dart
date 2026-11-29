import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../itunes.dart';
import '../screens/current_detail_screen.dart';
import '../theme.dart';

void _openDetail(BuildContext context, CurrentMovie movie) {
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => CurrentDetailScreen(movie: movie)),
  );
}

/// Poster card for a current movie.
class CurrentCard extends StatelessWidget {
  final CurrentMovie movie;
  const CurrentCard({super.key, required this.movie});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _openDetail(context, movie),
      child: SizedBox(
        width: 132,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: CachedNetworkImage(
                  imageUrl: movie.posterUrl,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(color: kSurfaceAlt),
                  errorWidget: (_, __, ___) => Container(
                    color: kSurfaceAlt,
                    alignment: Alignment.center,
                    child: const Icon(Icons.movie, color: kMuted),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(movie.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, height: 1.2, color: Colors.white)),
            if (movie.year != null)
              Text(movie.year!, style: const TextStyle(fontSize: 11, color: kMuted)),
          ],
        ),
      ),
    );
  }
}

/// A titled row of current movies from an iTunes feed.
class CurrentRow extends StatefulWidget {
  final String title;
  final int? genre;
  final ItunesService service;
  const CurrentRow({super.key, required this.title, this.genre, required this.service});

  @override
  State<CurrentRow> createState() => _CurrentRowState();
}

class _CurrentRowState extends State<CurrentRow> {
  late Future<List<CurrentMovie>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.service.feed(genre: widget.genre, limit: 50);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<CurrentMovie>>(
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
                itemBuilder: (_, i) => CurrentCard(movie: items[i]),
              ),
            ),
            const SizedBox(height: 10),
          ],
        );
      },
    );
  }
}

/// Hero banner featuring the top current movie.
class CurrentBanner extends StatefulWidget {
  final ItunesService service;
  const CurrentBanner({super.key, required this.service});

  @override
  State<CurrentBanner> createState() => _CurrentBannerState();
}

class _CurrentBannerState extends State<CurrentBanner> {
  late Future<CurrentMovie?> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<CurrentMovie?> _load() async {
    try {
      final list = await widget.service.feed(limit: 10);
      return list.isNotEmpty ? list.first : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CurrentMovie?>(
      future: _future,
      builder: (context, snapshot) {
        final movie = snapshot.data;
        final height = (MediaQuery.of(context).size.height * 0.6).clamp(400.0, 620.0);
        if (movie == null) return SizedBox(height: height, child: Container(color: kSurface));
        return SizedBox(
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CachedNetworkImage(
                imageUrl: movie.posterUrl,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                errorWidget: (_, __, ___) => Container(color: kSurface),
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
                bottom: 28,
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
                      child: const Text('NOW TRENDING',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.8)),
                    ),
                    const SizedBox(height: 10),
                    Text(movie.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 30, fontWeight: FontWeight.w800, color: Colors.white, height: 1.1)),
                    if (movie.genre != null || movie.year != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        [movie.year, movie.genre].where((e) => e != null).join('  •  '),
                        style: const TextStyle(color: Color(0xFFDADADA), fontSize: 13),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                      ),
                      onPressed: () => _openDetail(context, movie),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Watch Trailer & Info',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
