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

/// Search across everything, with filters (year / genre / sort) + pagination on
/// the free public-domain results.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

const _sortOptions = {
  'Most downloaded': 'downloads desc',
  'Newest': 'year desc',
  'Oldest': 'year asc',
  'A–Z': 'titleSorter asc',
};
const _genreOptions = {
  'Any genre': '',
  'Action': 'action',
  'Comedy': 'comedy',
  'Horror': 'horror',
  'Sci-Fi': 'science fiction',
  'Drama': 'drama',
  'Romance': 'romance',
  'Thriller': 'thriller',
  'Western': 'western',
  'Animation': 'animation',
  'Documentary': 'documentary',
  'Martial Arts': 'kung fu',
};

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
  Future<List<TvShow>>? _tvFuture;
  Future<List<WikiVideo>>? _wikiFuture;
  Future<List<Anime>>? _animeFuture;
  Future<List<CineItem>>? _cineFuture;

  // Paginated, filtered archive results.
  final List<TitleItem> _archiveItems = [];
  int _archivePage = 1;
  bool _archiveLoading = false;
  bool _archiveDone = false;

  // Filters.
  String _sort = 'downloads desc';
  String _genre = '';
  RangeValues _years = const RangeValues(1900, 2026);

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
      _archiveItems.clear();
      _archivePage = 1;
      _archiveDone = false;
    });
    _loadArchive();
    final custom = await _custom.search(query);
    final hard = _hardcoded.where((m) => m.title.toLowerCase().contains(q)).toList();
    if (!mounted) return;
    setState(() => _mine = [...custom, ...hard]);
  }

  String _buildArchiveQuery() {
    final b = StringBuffer('($_lastQuery) AND mediatype:(movies)');
    if (_genre.isNotEmpty) b.write(' AND ($_genre)');
    final from = _years.start.round();
    final to = _years.end.round();
    if (from > 1900 || to < 2026) b.write(' AND year:[$from TO $to]');
    return b.toString();
  }

  Future<void> _loadArchive() async {
    if (_archiveLoading || _archiveDone || _lastQuery.isEmpty) return;
    setState(() => _archiveLoading = true);
    try {
      final batch = await _archive.search(_buildArchiveQuery(),
          rows: 30, page: _archivePage, sort: _sort);
      if (!mounted) return;
      setState(() {
        _archiveItems.addAll(batch);
        _archivePage++;
        _archiveLoading = false;
        if (batch.isEmpty) _archiveDone = true;
      });
    } catch (_) {
      if (mounted) setState(() => _archiveLoading = false);
    }
  }

  void _applyFilters() {
    setState(() {
      _archiveItems.clear();
      _archivePage = 1;
      _archiveDone = false;
    });
    _loadArchive();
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
      body: _lastQuery.isEmpty ? _empty() : _results(),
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
        _header('Free to Stream & Download'),
        _filterBar(),
        _archiveSection(),
      ],
    );
  }

  Widget _filterBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _dropdown(
                value: _sortOptions.entries
                    .firstWhere((e) => e.value == _sort, orElse: () => _sortOptions.entries.first)
                    .key,
                items: _sortOptions.keys.toList(),
                icon: Icons.sort,
                onChanged: (label) {
                  _sort = _sortOptions[label]!;
                  _applyFilters();
                },
              ),
              _dropdown(
                value: _genreOptions.entries
                    .firstWhere((e) => e.value == _genre, orElse: () => _genreOptions.entries.first)
                    .key,
                items: _genreOptions.keys.toList(),
                icon: Icons.category_outlined,
                onChanged: (label) {
                  _genre = _genreOptions[label]!;
                  _applyFilters();
                },
              ),
              ActionChip(
                backgroundColor: kSurfaceAlt,
                side: BorderSide.none,
                avatar: const Icon(Icons.calendar_today, size: 15, color: kMuted),
                label: Text(
                  '${_years.start.round()}–${_years.end.round()}',
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
                onPressed: _pickYears,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dropdown({
    required String value,
    required List<String> items,
    required IconData icon,
    required ValueChanged<String> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: kSurfaceAlt, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: kMuted),
          const SizedBox(width: 6),
          DropdownButton<String>(
            value: value,
            underline: const SizedBox.shrink(),
            isDense: true,
            dropdownColor: kSurface,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            items: items
                .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                .toList(),
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _pickYears() async {
    RangeValues temp = _years;
    final result = await showDialog<RangeValues>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text('Release years', style: TextStyle(color: Colors.white)),
        content: StatefulBuilder(
          builder: (ctx, setLocal) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${temp.start.round()} – ${temp.end.round()}',
                  style: const TextStyle(color: kMuted)),
              RangeSlider(
                values: temp,
                min: 1900,
                max: 2026,
                divisions: 126,
                activeColor: kAccent,
                labels: RangeLabels('${temp.start.round()}', '${temp.end.round()}'),
                onChanged: (v) => setLocal(() => temp = v),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAccent),
            onPressed: () => Navigator.pop(ctx, temp),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (result != null) {
      _years = result;
      _applyFilters();
    }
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
    if (_archiveItems.isEmpty) {
      if (_archiveLoading) {
        return const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text('No free movies for "$_lastQuery" with these filters.',
            style: const TextStyle(color: kMuted)),
      );
    }
    return Column(
      children: [
        _grid(_archiveItems.length,
            (i) => PosterCard(item: _archiveItems[i], width: double.infinity)),
        const SizedBox(height: 12),
        if (!_archiveDone)
          Center(
            child: _archiveLoading
                ? const Padding(
                    padding: EdgeInsets.all(8),
                    child: SizedBox(
                        width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)))
                : OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: kSurfaceAlt)),
                    onPressed: _loadArchive,
                    icon: const Icon(Icons.expand_more),
                    label: const Text('Load more'),
                  ),
          ),
      ],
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
