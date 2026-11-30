import 'package:flutter/material.dart';

import 'package:cached_network_image/cached_network_image.dart';

import '../cinemeta.dart';
import '../free_movies/custom_catalog.dart';
import '../free_movies/free_movie.dart';
import '../itunes.dart';
import '../jikan.dart';
import '../library.dart';
import '../services/archive_service.dart';
import '../personalization.dart';
import '../theme.dart';
import '../tvmaze.dart';
import '../widgets/anime_widgets.dart';
import '../widgets/category_shelf.dart';
import '../widgets/cine_widgets.dart';
import '../widgets/content_row.dart';
import '../widgets/current_widgets.dart';
import '../widgets/hero_carousel.dart';
import '../widgets/library_row.dart';
import '../widgets/personalization_widgets.dart';
import '../widgets/tv_widgets.dart';
import '../widgets/wiki_widgets.dart';
import '../wikimedia.dart';
import 'admin_screen.dart';
import 'downloads_screen.dart';
import 'endless_movies_screen.dart';
import 'for_you_screen.dart';
import 'free_movie_detail_screen.dart';
import 'free_movies_screen.dart';
import 'my_stuff_screen.dart';
import 'notifications_screen.dart';
import 'player_screen.dart';
import 'providers_screen.dart';
import 'search_screen.dart';

/// Landing screen: a current-movies hero + rows (Apple feeds) on top, then the
/// free, downloadable public-domain library below.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final archive = ArchiveService();
    final library = LibraryService();
    final wiki = WikimediaService();
    final itunes = ItunesService();
    final jikan = JikanService();
    final cine = CinemetaService();
    final tv = TvmazeService();
    return Scaffold(
      extendBodyBehindAppBar: false,
      appBar: AppBar(
        title: Row(
          children: const [
            Icon(Icons.play_circle_fill, color: kAccent, size: 26),
            SizedBox(width: 8),
            Text(
              'StreamVerse',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 20,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black54, Colors.transparent],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Search full movies',
            icon: const Icon(Icons.search, size: 26),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SearchScreen()),
            ),
          ),
          IconButton(
            tooltip: 'All Movies',
            icon: const Icon(Icons.grid_view_outlined, size: 22),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const EndlessMoviesScreen()),
            ),
          ),
          IconButton(
            tooltip: 'For You',
            icon: const Icon(Icons.auto_awesome_outlined, size: 23),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ForYouScreen()),
            ),
          ),
          const _NotificationBell(),
          IconButton(
            tooltip: 'My Library (upload)',
            icon: const Icon(Icons.cloud_upload_outlined, size: 24),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AdminScreen()),
            ),
          ),
          IconButton(
            tooltip: 'My Stuff / Account',
            icon: const Icon(Icons.person_outline, size: 24),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const MyStuffScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Downloads',
            icon: const Icon(Icons.download_outlined, size: 24),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const DownloadsScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Connected providers',
            icon: const Icon(Icons.hub_outlined, size: 22),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ProvidersScreen()),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          const HeroCarousel(),
          const SizedBox(height: 8),
          // Auto-scrolling category strip — tap to see that category's movies.
          const CategoryShelf(),
          const _ContinueRow(),
          const _WatchlistRow(),
          // Your own uploads lead the feed.
          const _CustomCatalogRow(),
          // New & trending (current releases) mixed with the free full-movie
          // library — an endless home of movies.
          CurrentRow(title: 'New & Trending Movies', genre: null, service: itunes),
          CineRow(title: 'Popular Movies', loader: () => cine.top('movie')),
          const _FreeMoviesRow(),
          AnimeRow(title: 'Trending Anime', loader: jikan.top),
          ContentRow(title: 'Popular Full Movies',
              query: 'collection:(feature_films) AND mediatype:(movies)',
              sort: 'downloads desc', service: archive),
          CurrentRow(title: 'Action & Adventure', genre: 4401, service: itunes),
          ContentRow(title: 'Cartoons & Animation',
              query: 'collection:(animationandcartoons) AND mediatype:(movies)',
              sort: 'downloads desc', service: archive),
          CurrentRow(title: 'Comedy', genre: 4404, service: itunes),
          CineRow(title: 'Popular Series', loader: () => cine.top('series')),
          TvShowRow(title: 'Top Rated Shows', loader: tv.topRated),
          CurrentRow(title: 'Drama', genre: 4406, service: itunes),
          ContentRow(title: 'Sci-Fi & Horror',
              query: 'collection:(SciFi_Horror) AND mediatype:(movies)',
              sort: 'downloads desc', service: archive),
          CurrentRow(title: 'Sci-Fi & Fantasy', genre: 4413, service: itunes),
          AnimeRow(title: 'Anime This Season', loader: jikan.seasonNow),
          CurrentRow(title: 'Horror & Thriller', genre: 4408, service: itunes),
          ContentRow(title: 'Action & Martial Arts',
              query: '(kung fu OR martial arts OR action) AND collection:(feature_films) AND mediatype:(movies)',
              sort: 'downloads desc', service: archive),
          LibraryRow(service: library),
          ContentRow(title: 'Classic TV',
              query: 'collection:(classic_tv) AND mediatype:(movies)',
              sort: 'downloads desc', service: archive),
          TvShowRow(title: 'On TV Today', loader: () => tv.schedule()),
          ContentRow(title: 'Film Noir',
              query: 'collection:(Film_Noir) AND mediatype:(movies)',
              sort: 'downloads desc', service: archive),
          ContentRow(title: 'Westerns',
              query: '(western) AND collection:(feature_films) AND mediatype:(movies)',
              sort: 'downloads desc', service: archive),
          ContentRow(title: 'Silent Era',
              query: 'collection:(silent_films) AND mediatype:(movies)',
              sort: 'downloads desc', service: archive),
          WikiRow(title: 'Hidden Gems', query: 'feature film', service: wiki),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: kSurfaceAlt, padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const EndlessMoviesScreen()),
                ),
                icon: const Icon(Icons.all_inclusive),
                label: const Text('Browse all movies'),
              ),
            ),
          ),
          const _Footer(),
        ],
      ),
    );
  }
}


class _ContinueRow extends StatefulWidget {
  const _ContinueRow();

  @override
  State<_ContinueRow> createState() => _ContinueRowState();
}

class _ContinueRowState extends State<_ContinueRow> {
  final _svc = PersonalizationService();
  late Future<List<ContinueItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<ContinueItem>> _load() async {
    if (!_svc.isSignedIn) return const [];
    try {
      return await _svc.continueWatching();
    } catch (_) {
      return const [];
    }
  }

  void _resume(ContinueItem c) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PlayerScreen(
        url: c.playUrl,
        title: c.title,
        downloadLink: c.downloadUrl,
        track: true,
        trackKind: c.kind,
        trackPoster: c.posterUrl,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ContinueItem>>(
      future: _future,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const [];
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(children: [
                Icon(Icons.history, color: kAccent, size: 22),
                SizedBox(width: 8),
                Text('Continue Watching',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
              ]),
            ),
            SizedBox(
              height: 234,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final c = items[i];
                  return GestureDetector(
                    onTap: () => _resume(c),
                    child: SizedBox(
                      width: 132,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Stack(
                              children: [
                                AspectRatio(
                                  aspectRatio: 2 / 3,
                                  child: c.posterUrl != null && c.posterUrl!.isNotEmpty
                                      ? Image.network(c.posterUrl!, fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => Container(color: kSurfaceAlt))
                                      : Container(color: kSurfaceAlt),
                                ),
                                Positioned(
                                  left: 0, right: 0, bottom: 0,
                                  child: LinearProgressIndicator(
                                    value: c.fraction,
                                    minHeight: 4,
                                    backgroundColor: Colors.black54,
                                    valueColor: const AlwaysStoppedAnimation(kAccent),
                                  ),
                                ),
                                const Positioned.fill(
                                  child: Center(
                                    child: Icon(Icons.play_circle_fill, color: Colors.white70, size: 34),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(c.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5, height: 1.2, color: Colors.white)),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
          ],
        );
      },
    );
  }
}

class _WatchlistRow extends StatefulWidget {
  const _WatchlistRow();

  @override
  State<_WatchlistRow> createState() => _WatchlistRowState();
}

class _WatchlistRowState extends State<_WatchlistRow> {
  final _svc = PersonalizationService();
  late Future<List<MediaRef>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<MediaRef>> _load() async {
    if (!_svc.isSignedIn) return const [];
    try {
      return await _svc.listOf(kWatchlist);
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MediaRef>>(
      future: _future,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const [];
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(children: [
                Icon(Icons.bookmark, color: kAccent, size: 22),
                SizedBox(width: 8),
                Text('My Watchlist',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
              ]),
            ),
            SizedBox(
              height: 234,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => MediaRefCard(ref: items[i]),
              ),
            ),
            const SizedBox(height: 10),
          ],
        );
      },
    );
  }
}

/// Free, instantly playable & downloadable public-domain movies.
class _FreeMoviesRow extends StatelessWidget {
  const _FreeMoviesRow();

  @override
  Widget build(BuildContext context) {
    final movies = FreeMoviesCatalog.featured;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Row(
            children: [
              const Icon(Icons.download_for_offline, color: kAccent, size: 22),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Free Movies — watch & download',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white)),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const FreeMoviesScreen()),
                ),
                child: const Text('See all', style: TextStyle(color: kAccent)),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 234,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: movies.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              final m = movies[i];
              return GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => FreeMovieDetailScreen(movie: m)),
                ),
                child: SizedBox(
                  width: 132,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: AspectRatio(
                          aspectRatio: 2 / 3,
                          child: Image.network(
                            m.posterDisplay,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                Container(color: kSurfaceAlt),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(m.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12.5, height: 1.2, color: Colors.white)),
                      Text(m.year,
                          style: const TextStyle(fontSize: 11, color: kMuted)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}

/// Your own uploaded full movies from CUSTOM_CATALOG_URL (catalog.json).
class _CustomCatalogRow extends StatefulWidget {
  const _CustomCatalogRow();

  @override
  State<_CustomCatalogRow> createState() => _CustomCatalogRowState();
}

class _CustomCatalogRowState extends State<_CustomCatalogRow> {
  late final Future<List<FreeMovie>> _future = CustomCatalog().fetch();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<FreeMovie>>(
      future: _future,
      builder: (context, snap) {
        final items = snap.data ?? const [];
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(children: [
                Icon(Icons.video_library, color: kAccent, size: 22),
                SizedBox(width: 8),
                Text('My Catalog',
                    style: TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
              ]),
            ),
            SizedBox(
              height: 234,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final m = items[i];
                  return GestureDetector(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => FreeMovieDetailScreen(movie: m))),
                    child: SizedBox(
                      width: 132,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: AspectRatio(
                              aspectRatio: 2 / 3,
                              child: m.poster.isEmpty
                                  ? Container(color: kSurfaceAlt, child: const Icon(Icons.movie, color: kMuted))
                                  : CachedNetworkImage(
                                      imageUrl: m.poster,
                                      fit: BoxFit.cover,
                                      placeholder: (_, __) => Container(color: kSurfaceAlt),
                                      errorWidget: (_, __, ___) => Container(
                                          color: kSurfaceAlt,
                                          child: const Icon(Icons.movie, color: kMuted)),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(m.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12.5, height: 1.2, color: Colors.white)),
                          if (m.year.isNotEmpty)
                            Text(m.year,
                                style: const TextStyle(fontSize: 11, color: kMuted)),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
          ],
        );
      },
    );
  }
}

/// Notification bell with an unread-count badge.
class _NotificationBell extends StatefulWidget {
  const _NotificationBell();

  @override
  State<_NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<_NotificationBell> {
  final _svc = NotificationsService();
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_svc.isSignedIn) return;
    try {
      final n = await _svc.unreadCount();
      if (mounted) setState(() => _unread = n);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        IconButton(
          tooltip: 'Notifications',
          icon: const Icon(Icons.notifications_none, size: 24),
          onPressed: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            );
            setState(() => _unread = 0);
          },
        ),
        if (_unread > 0)
          Positioned(
            top: 10,
            right: 8,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(color: kAccent, shape: BoxShape.circle),
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              child: Text(
                _unread > 9 ? '9+' : '$_unread',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 20, 16, 40),
      child: Text(
        'Current movies via Apple iTunes (trailers + where to watch). Free, '
        'downloadable titles from the Internet Archive and Wikimedia Commons '
        '(public-domain / openly licensed, with attribution). TV data & images from '
        'TVmaze.com (CC BY-SA). Movie/series metadata from Cinemeta. Anime info '
        'from Jikan / MyAnimeList. Facts from Wikidata. StreamVerse hosts no copyrighted media.',
        style: TextStyle(color: kMuted, fontSize: 12, height: 1.4),
      ),
    );
  }
}
