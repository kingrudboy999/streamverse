import 'package:flutter/material.dart';

import '../itunes.dart';
import '../jikan.dart';
import '../models/title_item.dart';
import '../services/archive_service.dart';
import '../theme.dart';
import '../tvmaze.dart';
import '../widgets/anime_widgets.dart';
import '../widgets/current_widgets.dart';
import '../widgets/poster_card.dart';
import '../widgets/tv_widgets.dart';
import '../widgets/wiki_widgets.dart';
import '../wikimedia.dart';

/// Search across current/recent movies (iTunes) and the free downloadable
/// public-domain library (Internet Archive).
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _archive = ArchiveService();
  final _itunes = ItunesService();
  final _tv = TvmazeService();
  final _wiki = WikimediaService();
  final _jikan = JikanService();
  final _controller = TextEditingController();

  Future<List<CurrentMovie>>? _currentFuture;
  Future<List<TitleItem>>? _archiveFuture;
  Future<List<TvShow>>? _tvFuture;
  Future<List<WikiVideo>>? _wikiFuture;
  Future<List<Anime>>? _animeFuture;
  String _lastQuery = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _run(String raw) {
    final query = raw.trim();
    if (query.isEmpty) return;
    setState(() {
      _lastQuery = query;
      _currentFuture = _itunes.search(query, limit: 40);
      _tvFuture = _tv.search(query);
      _wikiFuture = _wiki.search(query, limit: 20);
      _animeFuture = _jikan.search(query);
      _archiveFuture =
          _archive.search('($query) AND mediatype:(movies)', rows: 40, sort: 'downloads desc');
    });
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
            hintText: 'Search any movie (1960–2026)…',
            hintStyle: TextStyle(color: kMuted),
            border: InputBorder.none,
          ),
          style: const TextStyle(fontSize: 18, color: Colors.white),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => _run(_controller.text),
          ),
        ],
      ),
      body: _archiveFuture == null ? _empty() : _results(),
    );
  }

  Widget _empty() => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Search any movie — watch trailers for current releases, '
            'or stream & download the free classics.',
            textAlign: TextAlign.center,
            style: TextStyle(color: kMuted, fontSize: 15),
          ),
        ),
      );

  Widget _results() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        _currentSection(),
        _tvSection(),
        _animeSection(),
        _wikiSection(),
        _archiveSection(),
      ],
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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header('Anime (Jikan / MyAnimeList)'),
            _grid(items.length, (i) => AnimeCard(anime: items[i], width: double.infinity)),
          ],
        );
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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header('Freely-Licensed Video — Wikimedia Commons (downloadable)'),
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
          ],
        );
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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header('TV Shows (TVmaze)'),
            _grid(items.length, (i) => TvShowCard(show: items[i], width: double.infinity)),
          ],
        );
      },
    );
  }

  Widget _currentSection() {
    return FutureBuilder<List<CurrentMovie>>(
      future: _currentFuture,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const [];
        if (snapshot.connectionState == ConnectionState.waiting || items.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header('Current & Recent — Trailers + Where to Watch'),
            _grid(items.length, (i) => CurrentCard(movie: items[i])),
          ],
        );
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
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'No free downloads found for "$_lastQuery". '
              'Try a classic title, or check the Current section above.',
              style: const TextStyle(color: kMuted),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header('Free to Stream & Download'),
            _grid(items.length, (i) => PosterCard(item: items[i], width: double.infinity)),
          ],
        );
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
