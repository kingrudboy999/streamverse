import 'package:flutter/material.dart';

import '../catalog.dart';
import '../cinemeta.dart';
import '../itunes.dart';
import '../jikan.dart';
import '../library.dart';
import '../services/archive_service.dart';
import '../personalization.dart';
import '../theme.dart';
import '../tvmaze.dart';
import '../widgets/anime_widgets.dart';
import '../widgets/cine_widgets.dart';
import '../widgets/content_row.dart';
import '../widgets/current_widgets.dart';
import '../widgets/library_row.dart';
import '../widgets/personalization_widgets.dart';
import '../widgets/tv_widgets.dart';
import '../widgets/wiki_widgets.dart';
import '../wikimedia.dart';
import 'admin_screen.dart';
import 'downloads_screen.dart';
import 'my_stuff_screen.dart';
import 'player_screen.dart';
import 'providers_screen.dart';
import 'search_screen.dart';
import 'tv_browse_screen.dart';

/// Landing screen: a current-movies hero + rows (Apple feeds) on top, then the
/// free, downloadable public-domain library below.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final archive = ArchiveService();
    final itunes = ItunesService();
    final library = LibraryService();
    final tv = TvmazeService();
    final wiki = WikimediaService();
    final jikan = JikanService();
    final cine = CinemetaService();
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
            icon: const Icon(Icons.search, size: 26),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SearchScreen()),
            ),
          ),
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
          const SizedBox(height: 4),
          const _ContinueRow(),
          const _WatchlistRow(),
          // ---- AVAILABLE NOW: verified playable + downloadable sources ----
          const _SectionHeader(
            'Available Now — Play & Download',
            'Verified free & licensed sources you can stream and download right now',
            icon: Icons.play_circle_fill,
            divider: false,
          ),
          LibraryRow(service: library),
          ContentRow(
            title: 'Recently Added',
            query: 'collection:(feature_films) AND mediatype:(movies)',
            sort: 'addeddate desc',
            service: archive,
          ),
          for (final category in kCategories)
            ContentRow(
              title: category.title,
              query: category.query,
              sort: category.sort,
              service: archive,
            ),
          WikiRow(
            title: 'Freely-Licensed Films (Wikimedia Commons)',
            query: 'feature film',
            service: wiki,
          ),
          // ---- DISCOVER: metadata only (info + where to watch) ----
          const _SectionHeader(
            'Discover — Info & Where to Watch',
            'Catalogue entries (not full video). Tap to find a legal source or where to watch.',
            icon: Icons.travel_explore,
          ),
          CurrentBanner(service: itunes),
          const SizedBox(height: 8),
          CineRow(title: 'Popular Movies', loader: () => cine.top('movie')),
          CineRow(title: 'Popular Series', loader: () => cine.top('series')),
          for (final c in kCurrentCategories)
            CurrentRow(title: c.title, genre: c.genre, service: itunes),
          _TvHeader(
            onBrowse: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const TvBrowseScreen()),
            ),
          ),
          TvShowRow(title: 'Top Rated TV Shows', loader: tv.topRated),
          TvShowRow(title: 'On TV Today', loader: () => tv.schedule()),
          AnimeRow(title: 'Top Anime', loader: jikan.top),
          AnimeRow(title: 'Anime This Season', loader: jikan.seasonNow),
          const _Footer(),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool divider;
  const _SectionHeader(this.title, this.subtitle,
      {this.icon = Icons.download_for_offline, this.divider = true});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (divider) Container(height: 1, color: kSurfaceAlt),
          if (divider) const SizedBox(height: 16),
          Row(
            children: [
              Icon(icon, color: kAccent, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: kMuted, fontSize: 12.5)),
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

class _TvHeader extends StatelessWidget {
  final VoidCallback onBrowse;
  const _TvHeader({required this.onBrowse});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 1, color: kSurfaceAlt),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.tv, color: kAccent, size: 22),
              const SizedBox(width: 8),
              const Text('TV Shows',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
              const Spacer(),
              TextButton(onPressed: onBrowse, child: const Text('Browse all')),
            ],
          ),
          const Text('Show info, cast, seasons & episodes — data from TVmaze (CC BY-SA)',
              style: TextStyle(color: kMuted, fontSize: 12.5)),
        ],
      ),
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
