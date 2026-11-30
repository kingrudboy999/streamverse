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
import 'anime_hub_screen.dart';
import 'categories_screen.dart';
import 'downloads_screen.dart';
import 'endless_movies_screen.dart';
import 'for_you_screen.dart';
import 'free_movie_detail_screen.dart';
import 'free_movies_screen.dart';
import 'my_stuff_screen.dart';
import 'notifications_screen.dart';
import 'player_screen.dart';
import 'search_screen.dart';

/// MovieBox-style landing screen: sticky search bar, scrollable filter tabs that
/// swap the feed, a hero carousel, visual category cards, and dense poster rows
/// (each with an "All ›" link) — all backed by the existing data feeds.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const _tabs = ['For You', 'Movies', 'Anime', 'TV', 'Kids'];

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: _tabs.length,
      child: Scaffold(
        backgroundColor: kBackground,
        endDrawer: const _HomeMenuDrawer(),
        body: NestedScrollView(
          headerSliverBuilder: (ctx, _) => [
            SliverAppBar(
              pinned: true,
              floating: true,
              snap: true,
              backgroundColor: kBackground,
              elevation: 0,
              titleSpacing: 12,
              title: const _SearchField(),
              actions: [
                Builder(
                  builder: (c) => IconButton(
                    tooltip: 'Menu',
                    icon: const Icon(Icons.menu, size: 26),
                    onPressed: () => Scaffold.of(c).openEndDrawer(),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              bottom: const TabBar(
                isScrollable: true,
                indicatorColor: kAccent,
                indicatorWeight: 3,
                labelColor: Colors.white,
                unselectedLabelColor: kMuted,
                labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                tabs: [
                  Tab(text: 'For You'),
                  Tab(text: 'Movies'),
                  Tab(text: 'Anime'),
                  Tab(text: 'TV'),
                  Tab(text: 'Kids'),
                ],
              ),
            ),
          ],
          body: const TabBarView(
            children: [
              _ForYouFeed(),
              _MoviesFeed(),
              _AnimeFeed(),
              _TvFeed(),
              _KidsFeed(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tappable search field in the app bar → opens the full search screen.
class _SearchField extends StatelessWidget {
  const _SearchField();
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const SearchScreen())),
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: kSurface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: kSurfaceAlt),
        ),
        child: Row(children: const [
          Icon(Icons.search, color: kMuted, size: 20),
          SizedBox(width: 8),
          Text('Search movies, anime, TV…', style: TextStyle(color: kMuted, fontSize: 14)),
        ]),
      ),
    );
  }
}

/// Horizontal image-backed category cards (MovieBox style).
class _CategoryCards extends StatelessWidget {
  const _CategoryCards();

  @override
  Widget build(BuildContext context) {
    final cats = <_Cat>[
      _Cat('All', [Color(0xFFE50914), Color(0xFFB00710)], () => const EndlessMoviesScreen()),
      _Cat('Trending', [Color(0xFFFF5252), Color(0xFF7A1FA2)], () => const EndlessMoviesScreen()),
      _Cat('Movies', [Color(0xFF1565C0), Color(0xFF0B3C7A)], () => const EndlessMoviesScreen()),
      _Cat('Anime', [Color(0xFF8E24AA), Color(0xFF4A148C)], () => const AnimeHubScreen()),
      _Cat('Genres', [Color(0xFF00897B), Color(0xFF004D40)], () => const CategoriesScreen()),
      _Cat('Latest', [Color(0xFFEF6C00), Color(0xFF8A3B00)], () => const EndlessMoviesScreen()),
    ];
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: cats.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final c = cats[i];
          return GestureDetector(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => c.screen())),
            child: Container(
              width: 128,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                    colors: c.colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
              ),
              alignment: Alignment.bottomLeft,
              padding: const EdgeInsets.all(12),
              child: Text(c.label,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
            ),
          );
        },
      ),
    );
  }
}

class _Cat {
  final String label;
  final List<Color> colors;
  final Widget Function() screen;
  _Cat(this.label, this.colors, this.screen);
}

void _openAll(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => const EndlessMoviesScreen()));

class _ForYouFeed extends StatelessWidget {
  const _ForYouFeed();
  @override
  Widget build(BuildContext context) {
    final archive = ArchiveService();
    final itunes = ItunesService();
    final jikan = JikanService();
    final cine = CinemetaService();
    return ListView(
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        const HeroCarousel(),
        const SizedBox(height: 10),
        const _CategoryCards(),
        const SizedBox(height: 6),
        const _ContinueRow(),
        const _WatchlistRow(),
        const _CustomCatalogRow(),
        CurrentRow(title: 'New & Trending Movies', genre: null, service: itunes),
        CineRow(title: 'Popular Movies', loader: () => cine.top('movie')),
        const _FreeMoviesRow(),
        AnimeRow(title: 'Trending Anime', loader: jikan.top),
        ContentRow(title: 'Popular Full Movies',
            query: 'collection:(feature_films) AND mediatype:(movies)',
            sort: 'downloads desc', service: archive, onSeeAll: () => _openAll(context)),
        CurrentRow(title: 'Action & Adventure', genre: 4401, service: itunes),
        const _Footer(),
      ],
    );
  }
}

class _MoviesFeed extends StatelessWidget {
  const _MoviesFeed();
  @override
  Widget build(BuildContext context) {
    final archive = ArchiveService();
    final itunes = ItunesService();
    final cine = CinemetaService();
    final library = LibraryService();
    final wiki = WikimediaService();
    void all() => _openAll(context);
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 20),
      children: [
        CurrentRow(title: 'New & Trending Movies', genre: null, service: itunes),
        CineRow(title: 'Popular Movies', loader: () => cine.top('movie')),
        ContentRow(title: 'Popular Full Movies',
            query: 'collection:(feature_films) AND mediatype:(movies)',
            sort: 'downloads desc', service: archive, onSeeAll: all),
        CurrentRow(title: 'Action & Adventure', genre: 4401, service: itunes),
        CurrentRow(title: 'Comedy', genre: 4404, service: itunes),
        CurrentRow(title: 'Drama', genre: 4406, service: itunes),
        ContentRow(title: 'Sci-Fi & Horror',
            query: 'collection:(SciFi_Horror) AND mediatype:(movies)',
            sort: 'downloads desc', service: archive, onSeeAll: all),
        CurrentRow(title: 'Sci-Fi & Fantasy', genre: 4413, service: itunes),
        CurrentRow(title: 'Horror & Thriller', genre: 4408, service: itunes),
        ContentRow(title: 'Action & Martial Arts',
            query: '(kung fu OR martial arts OR action) AND collection:(feature_films) AND mediatype:(movies)',
            sort: 'downloads desc', service: archive, onSeeAll: all),
        LibraryRow(service: library),
        ContentRow(title: 'Film Noir',
            query: 'collection:(Film_Noir) AND mediatype:(movies)',
            sort: 'downloads desc', service: archive, onSeeAll: all),
        ContentRow(title: 'Westerns',
            query: '(western) AND collection:(feature_films) AND mediatype:(movies)',
            sort: 'downloads desc', service: archive, onSeeAll: all),
        ContentRow(title: 'Silent Era',
            query: 'collection:(silent_films) AND mediatype:(movies)',
            sort: 'downloads desc', service: archive, onSeeAll: all),
        WikiRow(title: 'Hidden Gems', query: 'feature film', service: wiki),
        _seeAllButton(context),
      ],
    );
  }
}

class _AnimeFeed extends StatelessWidget {
  const _AnimeFeed();
  @override
  Widget build(BuildContext context) {
    final jikan = JikanService();
    final archive = ArchiveService();
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 20),
      children: [
        AnimeRow(title: 'Trending Anime', loader: jikan.top),
        AnimeRow(title: 'Anime This Season', loader: jikan.seasonNow),
        ContentRow(title: 'Cartoons & Animation',
            query: 'collection:(animationandcartoons) AND mediatype:(movies)',
            sort: 'downloads desc', service: archive),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: kAccent, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const AnimeHubScreen())),
              icon: const Icon(Icons.animation),
              label: const Text('Open Anime Hub'),
            ),
          ),
        ),
      ],
    );
  }
}

class _TvFeed extends StatelessWidget {
  const _TvFeed();
  @override
  Widget build(BuildContext context) {
    final cine = CinemetaService();
    final tv = TvmazeService();
    final archive = ArchiveService();
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 20),
      children: [
        CineRow(title: 'Popular Series', loader: () => cine.top('series')),
        TvShowRow(title: 'Top Rated Shows', loader: tv.topRated),
        TvShowRow(title: 'On TV Today', loader: () => tv.schedule()),
        ContentRow(title: 'Classic TV',
            query: 'collection:(classic_tv) AND mediatype:(movies)',
            sort: 'downloads desc', service: archive),
      ],
    );
  }
}

class _KidsFeed extends StatelessWidget {
  const _KidsFeed();
  @override
  Widget build(BuildContext context) {
    final archive = ArchiveService();
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 20),
      children: [
        ContentRow(title: 'Cartoons & Animation',
            query: 'collection:(animationandcartoons) AND mediatype:(movies)',
            sort: 'downloads desc', service: archive),
        ContentRow(title: 'Classic Cartoons',
            query: 'collection:(classic_cartoons) AND mediatype:(movies)',
            sort: 'downloads desc', service: archive),
        ContentRow(title: 'Family & Animation Movies',
            query: '(family OR animation) AND collection:(feature_films) AND mediatype:(movies)',
            sort: 'downloads desc', service: archive),
      ],
    );
  }
}

Widget _seeAllButton(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
              backgroundColor: kSurfaceAlt, padding: const EdgeInsets.symmetric(vertical: 14)),
          onPressed: () => _openAll(context),
          icon: const Icon(Icons.all_inclusive),
          label: const Text('Browse all movies'),
        ),
      ),
    );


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

/// Side menu holding every top-bar action, each with its name.
class _HomeMenuDrawer extends StatefulWidget {
  const _HomeMenuDrawer();

  @override
  State<_HomeMenuDrawer> createState() => _HomeMenuDrawerState();
}

class _HomeMenuDrawerState extends State<_HomeMenuDrawer> {
  final _notifs = NotificationsService();
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _loadUnread();
  }

  Future<void> _loadUnread() async {
    if (!_notifs.isSignedIn) return;
    try {
      final n = await _notifs.unreadCount();
      if (mounted) setState(() => _unread = n);
    } catch (_) {}
  }

  void _go(Widget screen) {
    Navigator.of(context).pop(); // close the drawer
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: kSurface,
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Row(children: [
                Icon(Icons.play_circle_fill, color: kAccent, size: 26),
                SizedBox(width: 8),
                Text('StreamVerse',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
              ]),
            ),
            const Divider(color: kSurfaceAlt, height: 1),
            _item(Icons.search, 'Search', const SearchScreen()),
            _item(Icons.grid_view_outlined, 'All Movies', const EndlessMoviesScreen()),
            _item(Icons.animation, 'Anime', const AnimeHubScreen()),
            _item(Icons.auto_awesome_outlined, 'For You', const ForYouScreen()),
            _item(Icons.notifications_none, 'Notifications', const NotificationsScreen(),
                badge: _unread),
            _item(Icons.cloud_upload_outlined, 'My Library', const AdminScreen()),
            _item(Icons.person_outline, 'My Stuff', const MyStuffScreen()),
            _item(Icons.download_outlined, 'Downloads', const DownloadsScreen()),
          ],
        ),
      ),
    );
  }

  Widget _item(IconData icon, String label, Widget screen, {int badge = 0}) {
    return ListTile(
      leading: Icon(icon, color: kAccent),
      title: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      trailing: badge > 0
          ? Container(
              padding: const EdgeInsets.all(5),
              decoration: const BoxDecoration(color: kAccent, shape: BoxShape.circle),
              constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
              child: Text(badge > 9 ? '9+' : '$badge',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
            )
          : const Icon(Icons.chevron_right, color: kMuted),
      onTap: () => _go(screen),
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
