import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Thrown when no TMDB API key is available (no Vercel `TMDB_API_KEY` env on
/// web, no `--dart-define=TMDB_API_KEY=...` on mobile). The UI shows a friendly
/// "add a key" state instead of failing.
class TmdbNotConfigured implements Exception {
  const TmdbNotConfigured();
}

/// Client for The Movie Database (TMDB). Worldwide search + new/upcoming
/// releases + trailers + watch providers.
///
/// Key handling:
/// - Web: calls our same-origin `/api/tmdb` proxy, which holds the key in a
///   Vercel environment variable (never shipped to the browser).
/// - Mobile/desktop: calls TMDB directly using a compile-time
///   `--dart-define=TMDB_API_KEY=...` value.
class TmdbService {
  static const String _directKey = String.fromEnvironment('TMDB_API_KEY');
  static const String _apiBase = 'https://api.themoviedb.org/3';
  static const String imageBase = 'https://image.tmdb.org/t/p';

  bool get _useProxy => kIsWeb;
  bool get _hasDirectKey => _directKey.isNotEmpty;

  Uri _build(String path, Map<String, String> params) {
    if (_useProxy) {
      return Uri.base
          .resolve('/api/tmdb')
          .replace(queryParameters: {'path': path, ...params});
    }
    return Uri.parse('$_apiBase$path')
        .replace(queryParameters: {'api_key': _directKey, ...params});
  }

  Future<Map<String, dynamic>> _get(
      String path, Map<String, String> params) async {
    if (!_useProxy && !_hasDirectKey) throw const TmdbNotConfigured();
    final res = await http.get(_build(path, params));
    if (res.statusCode == 503 || res.statusCode == 401) {
      throw const TmdbNotConfigured();
    }
    if (res.statusCode != 200) {
      throw Exception('TMDB error (${res.statusCode})');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    if (data['configured'] == false) throw const TmdbNotConfigured();
    return data;
  }

  List<TmdbMovie> _parseList(Map<String, dynamic> data) {
    final results = (data['results'] as List?) ?? const [];
    return results
        .map((e) => TmdbMovie.fromJson(e as Map<String, dynamic>))
        .where((m) => m.id != 0)
        .toList();
  }

  /// Search any movie worldwide (Hollywood, anime, Korean, Chinese…).
  Future<List<TmdbMovie>> search(String query, {int page = 1}) async {
    final d = await _get('/search/movie', {
      'query': query,
      'include_adult': 'false',
      'page': '$page',
    });
    return _parseList(d);
  }

  /// New & upcoming releases.
  Future<List<TmdbMovie>> upcoming({int page = 1}) async {
    final d = await _get('/movie/upcoming', {'page': '$page'});
    return _parseList(d);
  }

  /// Discover by original language: ja (anime), ko (Korean), zh (Chinese).
  Future<List<TmdbMovie>> discoverByLanguage(String lang, {int page = 1}) async {
    final d = await _get('/discover/movie', {
      'with_original_language': lang,
      'sort_by': 'primary_release_date.desc',
      'include_adult': 'false',
      'page': '$page',
    });
    return _parseList(d);
  }

  /// Best YouTube trailer/teaser key for a movie, or null.
  Future<String?> trailerKey(int movieId) async {
    final d = await _get('/movie/$movieId/videos', const {});
    final results = (d['results'] as List?) ?? const [];
    String? teaser;
    for (final r in results) {
      final m = r as Map<String, dynamic>;
      if (m['site'] == 'YouTube') {
        if (m['type'] == 'Trailer') return m['key']?.toString();
        teaser ??= m['key']?.toString();
      }
    }
    return teaser;
  }

  /// Streaming providers (flatrate/rent/buy) for the user's region (US), with a
  /// TMDB "where to watch" link.
  Future<WatchProviders> watchProviders(int movieId, {String region = 'US'}) async {
    final d = await _get('/movie/$movieId/watch/providers', const {});
    final results = (d['results'] as Map<String, dynamic>?) ?? const {};
    final r = (results[region] as Map<String, dynamic>?) ??
        (results.values.isNotEmpty
            ? results.values.first as Map<String, dynamic>
            : const {});
    final names = <String>{};
    for (final kind in ['flatrate', 'free', 'ads', 'rent', 'buy']) {
      for (final p in (r[kind] as List?) ?? const []) {
        final n = (p as Map<String, dynamic>)['provider_name']?.toString();
        if (n != null) names.add(n);
      }
    }
    return WatchProviders(
      providers: names.toList(),
      link: r['link']?.toString(),
    );
  }
}

class WatchProviders {
  final List<String> providers;
  final String? link;
  const WatchProviders({required this.providers, this.link});
}

class TmdbMovie {
  final int id;
  final String title;
  final String? overview;
  final String? posterPath;
  final String? backdropPath;
  final DateTime? releaseDate;
  final double? voteAverage;
  final String? originalLanguage;

  const TmdbMovie({
    required this.id,
    required this.title,
    this.overview,
    this.posterPath,
    this.backdropPath,
    this.releaseDate,
    this.voteAverage,
    this.originalLanguage,
  });

  factory TmdbMovie.fromJson(Map<String, dynamic> j) {
    DateTime? rd;
    final raw = j['release_date']?.toString();
    if (raw != null && raw.length >= 10) rd = DateTime.tryParse(raw);
    final v = j['vote_average'];
    return TmdbMovie(
      id: (j['id'] as int?) ?? 0,
      title: (j['title'] ?? j['name'] ?? 'Untitled').toString(),
      overview: (j['overview']?.toString().trim().isEmpty ?? true)
          ? null
          : j['overview'].toString(),
      posterPath: j['poster_path']?.toString(),
      backdropPath: j['backdrop_path']?.toString(),
      releaseDate: rd,
      voteAverage: v is num ? v.toDouble() : null,
      originalLanguage: j['original_language']?.toString(),
    );
  }

  String? posterUrl([String size = 'w500']) =>
      posterPath == null ? null : '${TmdbService.imageBase}/$size$posterPath';

  String? backdropUrl([String size = 'w780']) =>
      backdropPath == null ? null : '${TmdbService.imageBase}/$size$backdropPath';

  String? get year =>
      releaseDate == null ? null : releaseDate!.year.toString();

  /// Released if there is no date (treat unknown as available) or the date is
  /// today or earlier.
  bool get isReleased =>
      releaseDate == null || !releaseDate!.isAfter(DateTime.now());

  int get daysUntilRelease {
    if (releaseDate == null) return 0;
    final diff = releaseDate!.difference(DateTime.now()).inHours / 24.0;
    return diff.ceil();
  }

  /// e.g. "December 18, 2026"
  String? get formattedReleaseDate {
    final d = releaseDate;
    if (d == null) return null;
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June', 'July',
      'August', 'September', 'October', 'November', 'December'
    ];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }
}
