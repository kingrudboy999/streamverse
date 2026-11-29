import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../free_movies/free_movie.dart';
import '../theme.dart';
import '../tmdb.dart';
import 'free_movie_detail_screen.dart';
import 'tmdb_detail_screen.dart';

enum _Mode {
  upcoming('Upcoming', null),
  anime('Anime (JA)', 'ja'),
  korean('Korean (KO)', 'ko'),
  chinese('Chinese (ZH)', 'zh');

  final String label;
  final String? lang;
  const _Mode(this.label, this.lang);
}

/// Worldwide movie search + new/upcoming discovery. Shows a RELEASED vs
/// NOT-YET-OUT badge with a countdown. Powered by TMDB, with a key-less
/// Internet Archive fallback for search.
class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final _tmdb = TmdbService();
  final _catalog = FreeMoviesCatalog();
  final _controller = TextEditingController();
  Timer? _debounce;

  _Mode _mode = _Mode.upcoming;
  String _query = '';
  List<TmdbMovie> _tmdbItems = [];
  List<FreeMovie> _archiveItems = [];
  bool _loading = false;
  bool _notConfigured = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      _query = v.trim();
      _run();
    });
  }

  Future<void> _run() async {
    setState(() {
      _loading = true;
      _error = null;
      _archiveItems = [];
    });
    try {
      if (_query.isNotEmpty) {
        final r = await _tmdb.search(_query);
        if (!mounted) return;
        setState(() {
          _tmdbItems = r;
          _notConfigured = false;
          _loading = false;
        });
      } else {
        final r = _mode.lang == null
            ? await _tmdb.upcoming()
            : await _tmdb.discoverByLanguage(_mode.lang!);
        if (!mounted) return;
        setState(() {
          _tmdbItems = r;
          _notConfigured = false;
          _loading = false;
        });
      }
    } on TmdbNotConfigured {
      // Fall back to the key-less Internet Archive catalogue for searches.
      List<FreeMovie> arch = [];
      if (_query.isNotEmpty) {
        try {
          arch = await _catalog.searchArchive(_query, rows: 20);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _notConfigured = true;
        _tmdbItems = [];
        _archiveItems = arch;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Something went wrong. Pull to retry.';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Search & Upcoming',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              onSubmitted: (v) {
                _query = v.trim();
                _run();
              },
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search any movie worldwide…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _controller.clear();
                          _query = '';
                          _run();
                        },
                      ),
                filled: true,
                fillColor: kSurfaceAlt,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          if (_query.isEmpty)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final m in _Mode.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(m.label),
                        selected: _mode == m,
                        onSelected: (_) {
                          setState(() => _mode = m);
                          _run();
                        },
                      ),
                    ),
                ],
              ),
            ),
          Expanded(child: _results()),
        ],
      ),
    );
  }

  Widget _results() {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: kAccent, strokeWidth: 2.5));
    }
    if (_error != null) {
      return _centerMsg(_error!, retry: true);
    }

    final children = <Widget>[];
    if (_notConfigured) children.add(const _ConfigBanner());

    if (_archiveItems.isNotEmpty) {
      children.add(const Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 6),
        child: Text('Free public-domain matches',
            style: TextStyle(
                color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
      ));
      children.addAll(_archiveItems.map((m) => _FreeRow(
            movie: m,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => FreeMovieDetailScreen(movie: m))),
          )));
    } else if (_tmdbItems.isNotEmpty) {
      children.addAll(_tmdbItems.map((m) => _ReleaseRow(
            movie: m,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => TmdbDetailScreen(movie: m))),
          )));
    } else if (!_notConfigured) {
      children.add(_centerMsg(
          _query.isEmpty ? 'Nothing to show yet.' : 'No results for "$_query".'));
    }

    return ListView(padding: const EdgeInsets.only(bottom: 24), children: children);
  }

  Widget _centerMsg(String msg, {bool retry = false}) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(msg,
              textAlign: TextAlign.center,
              style: const TextStyle(color: kMuted)),
          if (retry)
            TextButton(onPressed: _run, child: const Text('Retry')),
        ],
      ),
    );
  }
}

/// Banner shown when TMDB is not configured (no key); search still works via
/// the Internet Archive fallback.
class _ConfigBanner extends StatelessWidget {
  const _ConfigBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kSurfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kAccent.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: kAccent, size: 20),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Worldwide search, upcoming releases & trailers need a free TMDB '
              'API key. Until one is added, search falls back to free '
              'public-domain titles.',
              style: TextStyle(color: Colors.white, fontSize: 12.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

/// A free (public-domain) search result row.
class _FreeRow extends StatelessWidget {
  final FreeMovie movie;
  final VoidCallback onTap;
  const _FreeRow({required this.movie, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: 48,
          height: 68,
          child: CachedNetworkImage(
            imageUrl: movie.posterDisplay,
            fit: BoxFit.cover,
            placeholder: (_, __) => Container(color: kSurfaceAlt),
            errorWidget: (_, __, ___) =>
                Container(color: kSurfaceAlt, child: const Icon(Icons.movie, color: kMuted)),
          ),
        ),
      ),
      title: Text(movie.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 14)),
      subtitle: Text(
          [if (movie.year.isNotEmpty) movie.year, 'Free • Downloadable']
              .join('  •  '),
          style: const TextStyle(color: kMuted, fontSize: 12)),
      trailing: const Icon(Icons.download_for_offline, color: kAccent),
    );
  }
}

/// A TMDB movie row with a release-status badge + countdown.
class _ReleaseRow extends StatelessWidget {
  final TmdbMovie movie;
  final VoidCallback onTap;
  const _ReleaseRow({required this.movie, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final released = movie.isReleased;
    final poster = movie.posterUrl('w185');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 72,
                height: 104,
                child: poster == null
                    ? Container(color: kSurfaceAlt, child: const Icon(Icons.movie, color: kMuted))
                    : CachedNetworkImage(
                        imageUrl: poster,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => Container(color: kSurfaceAlt),
                        errorWidget: (_, __, ___) => Container(
                            color: kSurfaceAlt,
                            child: const Icon(Icons.movie, color: kMuted)),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(movie.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Row(children: [
                    _badge(released ? 'RELEASED' : 'NOT YET OUT',
                        released ? kAccent : kAccent2),
                    if (movie.year != null) ...[
                      const SizedBox(width: 8),
                      Text(movie.year!,
                          style: const TextStyle(color: kMuted, fontSize: 12.5)),
                    ],
                  ]),
                  const SizedBox(height: 6),
                  if (!released)
                    Text(
                      movie.formattedReleaseDate != null
                          ? 'Available ${movie.formattedReleaseDate} • In ${movie.daysUntilRelease} day${movie.daysUntilRelease == 1 ? '' : 's'}'
                          : 'Release date TBA',
                      style: const TextStyle(
                          color: kAccent2, fontSize: 12.5, fontWeight: FontWeight.w600),
                    )
                  else if (movie.overview != null)
                    Text(movie.overview!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: kMuted, fontSize: 12.5, height: 1.3)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration:
            BoxDecoration(color: color, borderRadius: BorderRadius.circular(5)),
        child: Text(text,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5)),
      );
}
