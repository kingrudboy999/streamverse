import 'package:flutter/material.dart';

import '../cinemeta.dart';
import '../free_movies/custom_catalog.dart';
import '../free_movies/free_movie.dart';
import '../itunes.dart';
import '../jikan.dart';
import '../models/title_item.dart';
import '../services/archive_service.dart';
import '../theme.dart';
import '../tvmaze.dart';
import '../widgets/anime_widgets.dart';
import '../widgets/cine_widgets.dart';
import '../widgets/current_widgets.dart';
import '../widgets/poster_card.dart';
import '../widgets/tv_widgets.dart';
import '../widgets/wiki_widgets.dart';
import '../wikimedia.dart';
import 'free_movie_detail_screen.dart';
import 'free_movies_screen.dart';

/// Search across everything: your catalogue + featured full movies, current /
/// recent releases (iTunes), movies & series (Cinemeta), anime (Jikan), TV
/// (TVmaze), Wikimedia, and the free public-domain archive.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _archive = ArchiveService();
  final _custom = CustomCatalog();
  final _itunes = ItunesService();
  final _tv = TvmazeService();
  final _wiki = WikimediaService();
  final _jikan = JikanService();
  final _cine = CinemetaService();
  final _controller = TextEditingController();

  List<FreeMovie> _mine = const [];
  Future<List<CurrentMovie>>? _currentFuture;
  Future<List<TitleItem>>? _archiveFuture;
  Future<List<TvShow>>? _tvFuture;
  Future<List<WikiVideo>>? _wikiFuture;
  Future<List<Anime>>? _animeFuture;
  Future<List<CineItem>>? _cineFuture;
  String _lastQuery = '';
  final List<String> _history = [];
  static const _suggestions = [
    'Action', 'Comedy', 'Horror', 'Charlie Chaplin', 'Nosferatu',
    'Spider-Man', 'Naruto', 'Kung Fu', 'Western', 'Sci-Fi',
  ];

  static final List<FreeMovie> _hardcoded = [
    ...FreeMoviesCatalog.featured,
    ...FreeMoviesCatalog.featuredAnime,
    ...FreeMoviesCatalog.featuredChinese,
    ...FreeMoviesCatalog.featuredKorean,
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _run(String raw) async {
    final query = raw.trim();
    if (query.isEmpty) return;
    _controller.text = query;
    final q = query.toLowerCase();
    setState(() {
      _lastQuery = query;
      _history.remove(query);
      _history.insert(0, query);
      if (_history.length > 8) _history.removeLast();
      _currentFuture = _itunes.search(query, limit: 40);
      _tvFuture = _tv.search(query);
      _wikiFuture = _wiki.search(query, limit: 20);
      _animeFuture = _jikan.search(query);
      _cineFuture = _cine.search('movie', query);
      _archiveFuture = _archive.search(
          '($query) AND mediatype:(movies)', rows: 40, sort: 'downloads desc');
    });
    final custom = await _custom.search(query);
    final hard = _hardcoded.where((m) => m.title.toLowerCase().contains(q)).toList();
    if (!mounted) return;
    setState(() => _mine = [...custom, ...hard]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kBackground,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: _run,
          decoration: const InputDecoration(
            hintText: 'Search any movie, show or anime…',
            hintStyle: TextStyle(color: kMuted),
            border: InputBorder.none,
          ),
          style: const TextStyle(fontSize: 18, color: Colors.white),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: () => _run(_controller.text)),
        ],
      ),
      body: _archiveFuture == null ? _empty() : _results(),
    );
  }

  Widget _empty() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Search everything — new releases, shows, anime, and free full movies '
          'you can watch & download in-app.',
          style: TextStyle(color: kMuted, fontSize: 14, height: 1.4),
        ),
        const SizedBox(height: 22),
        if (_history.isNotEmpty) ...[
          const Text('Recent', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: _history.map((q) => _chip(q, recent: true)).toList()),
          const SizedBox(height: 22),
        ],
        const Text('Try searching', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: _suggestions.map((q) => _chip(q)).toList()),
      ],
    );
  }

  Widget _chip(String q, {bool recent = false}) => ActionChip(
        backgroundColor: kSurface,
        side: BorderSide.none,
        avatar: Icon(recent ? Icons.history : Icons.search, size: 16, color: kMuted),
        label: Text(q, style: const TextStyle(color: Colors.white)),
        onPressed: () => _run(q),
      );

  Widget _results() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        if (_mine.isNotEmpty) ...[
          _header('Your catalogue & free full movies'),
          _freeGrid(_mine),
        ],
        _currentSection(),
        _cineSection(),
        _animeSection(),
        _tvSection(),
        _wikiSection(),
        _archiveSection(),
      ],
    );
  }

  Widget _freeGrid(List<FreeMovie> items) => _grid(
        items.length,
        (i) => FreePosterCard(
          movie: items[i],
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => FreeMovieDetailScreen(movie: items[i])),
          ),
        ),
      );

  Widget _currentSection() {
    return FutureBuilder<List<CurrentMovie>>(
      future: _currentFuture,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const [];
        if (snapshot.connectionState == ConnectionState.waiting || items.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _header('New & Recent Movies'),
          _grid(items.length, (i) => CurrentCard(movie: items[i])),
        ]);
      },
    );
  }

  Widget _cineSection() {
    return FutureBuilder<List<CineItem>>(
      future: _cineFuture,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const [];
        if (snapshot.connectionState == ConnectionState.waiting || items.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _header('Movies & Series'),
          _grid(items.length, (i) => CineCard(item: items[i], width: double.infinity)),
        ]);
      },
    );
  }

  Widget _animeSection() {
    return FutureBuilder<List<Anime>>(
      future: _animeFuture,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const [];
        if (snapshot.connectionState == ConnectionState.waiting || items.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _header('Anime'),
          _grid(items.length, (i) => AnimeCard(anime: items[i], width: double.infinity)),
        ]);
      },
    );
  }

  Widget _tvSection() {
    return FutureBuilder<List<TvShow>>(
      future: _tvFuture,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const [];
        if (snapshot.connectionState == ConnectionState.waiting || items.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _header('TV Shows'),
          _grid(items.length, (i) => TvShowCard(show: items[i], width: double.infinity)),
        ]);
      },
    );
  }

  Widget _wikiSection() {
    return FutureBuilder<List<WikiVideo>>(
      future: _wikiFuture,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const [];
        if (snapshot.connectionState == ConnectionState.waiting || items.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _header('Freely-Licensed Video (downloadable)'),
          SizedBox(
            height: 190,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) => WikiCard(video: items[i]),
            ),
          ),
          const SizedBox(height: 10),
        ]);
      },
    );
  }

  Widget _archiveSection() {
    return FutureBuilder<List<TitleItem>>(
      future: _archiveFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final items = snapshot.data ?? const [];
        if (items.isEmpty) {
          if (_mine.isNotEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Text('No free downloads found for "$_lastQuery". Try a classic title.',
                style: const TextStyle(color: kMuted)),
          );
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _header('Free to Stream & Download'),
          _grid(items.length, (i) => PosterCard(item: items[i], width: double.infinity)),
        ]);
      },
    );
  }

  Widget _header(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
        child: Text(text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
      );

  Widget _grid(int count, Widget Function(int) builder) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 150,
        childAspectRatio: 0.52,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: count,
      itemBuilder: (_, i) => builder(i),
    );
  }
}
