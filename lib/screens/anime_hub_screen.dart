import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../anime/anilist.dart';
import '../anime/anime_models.dart';
import '../services/archive_service.dart';
import '../theme.dart';
import '../widgets/anime_title_row.dart';
import '../widgets/content_row.dart';
import 'anime_title_detail_screen.dart';

/// Dedicated Anime hub. Discovery runs on AniList (free, always-on): trending,
/// popular, airing, upcoming, top-rated, movies, classics and by-genre, plus a
/// free-to-watch public-domain row from the Internet Archive. Opening any title
/// resolves an authorized stream on demand (AnimeDoc) with a free fallback.
class AnimeHubScreen extends StatefulWidget {
  const AnimeHubScreen({super.key});

  @override
  State<AnimeHubScreen> createState() => _AnimeHubScreenState();
}

class _AnimeHubScreenState extends State<AnimeHubScreen> {
  final _anilist = AniListService();
  final _archive = ArchiveService();

  // The full category set requested for the Anime section.
  static const List<String> _genres = [
    'Action', 'Adventure', 'Comedy', 'Drama', 'Fantasy', 'Romance', 'Horror',
    'Mystery', 'Thriller', 'Sci-Fi', 'Sports', 'Supernatural', 'Slice of Life',
    'Mecha', 'Music', 'Psychological', 'Mahou Shoujo', 'Ecchi',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      appBar: AppBar(
        backgroundColor: kBackground,
        title: const Text('Anime', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          _FeaturedBanner(loader: _anilist.featured),
          _genreStrip(),
          AnimeTitleRow(title: 'Trending Now', loader: _anilist.trending),
          AnimeTitleRow(title: 'Popular This Season', loader: _anilist.airing),
          AnimeTitleRow(title: 'Popular Anime', loader: _anilist.popular),
          AnimeTitleRow(title: 'Popular Anime Movies', loader: _anilist.movies),
          AnimeTitleRow(title: 'Top Rated', loader: _anilist.topRated),
          AnimeTitleRow(title: 'Upcoming', loader: _anilist.upcoming),
          AnimeTitleRow(title: 'Action', loader: () => _anilist.byGenre('Action')),
          AnimeTitleRow(title: 'Isekai', loader: () => _anilist.byGenre('Fantasy')),
          AnimeTitleRow(title: 'Romance', loader: () => _anilist.byGenre('Romance')),
          AnimeTitleRow(title: 'Comedy', loader: () => _anilist.byGenre('Comedy')),
          AnimeTitleRow(title: 'Classics', loader: _anilist.classics),
          // Genuinely free + downloadable public-domain animation.
          ContentRow(
            title: 'Free to Watch & Download (Public Domain)',
            query: 'animation cartoon anime',
            service: _archive,
          ),
        ],
      ),
    );
  }

  Widget _genreStrip() {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Text('Browse by genre',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
        ),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _genres.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => ActionChip(
              backgroundColor: kSurfaceAlt,
              side: BorderSide(color: kAccent.withValues(alpha: 0.4)),
              label: Text(_genres[i], style: const TextStyle(color: Colors.white)),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => AnimeGenreScreen(genre: _genres[i]),
              )),
            ),
          ),
        ),
      ]),
    );
  }
}

/// A full-width featured banner cycling the top trending title with artwork.
class _FeaturedBanner extends StatefulWidget {
  final Future<List<AnimeTitle>> Function() loader;
  const _FeaturedBanner({required this.loader});

  @override
  State<_FeaturedBanner> createState() => _FeaturedBannerState();
}

class _FeaturedBannerState extends State<_FeaturedBanner> {
  AnimeTitle? _title;

  @override
  void initState() {
    super.initState();
    widget.loader().then((list) {
      if (mounted && list.isNotEmpty) setState(() => _title = list.first);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final t = _title;
    if (t == null) {
      return Container(height: 220, color: kSurfaceAlt);
    }
    final img = (t.bannerUrl ?? '').isNotEmpty ? t.bannerUrl! : (t.posterUrl ?? '');
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => AnimeTitleDetailScreen(anime: t)),
      ),
      child: SizedBox(
        height: 240,
        child: Stack(fit: StackFit.expand, children: [
          if (img.isNotEmpty)
            CachedNetworkImage(imageUrl: img, fit: BoxFit.cover)
          else
            const ColoredBox(color: kSurfaceAlt),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, kBackground],
                stops: [0.3, 1.0],
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('FEATURED',
                  style: TextStyle(color: kAccent2, fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: 1.5)),
              const SizedBox(height: 4),
              Text(t.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: kAccent),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => AnimeTitleDetailScreen(anime: t)),
                ),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Watch', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Genre results grid (AniList).
class AnimeGenreScreen extends StatefulWidget {
  final String genre;
  const AnimeGenreScreen({super.key, required this.genre});

  @override
  State<AnimeGenreScreen> createState() => _AnimeGenreScreenState();
}

class _AnimeGenreScreenState extends State<AnimeGenreScreen> {
  late final Future<List<AnimeTitle>> _future =
      AniListService().byGenre(widget.genre, perPage: 48);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      appBar: AppBar(
        backgroundColor: kBackground,
        title: Text('${widget.genre} Anime', style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: FutureBuilder<List<AnimeTitle>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: kAccent));
          }
          final items = snap.data ?? const [];
          if (items.isEmpty) {
            return const Center(
              child: Text('No titles found.', style: TextStyle(color: kMuted)),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 150,
              childAspectRatio: 0.52,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: items.length,
            itemBuilder: (_, i) => AnimeTitleCard(anime: items[i], width: 150),
          );
        },
      ),
    );
  }
}
