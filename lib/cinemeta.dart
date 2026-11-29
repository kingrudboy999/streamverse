import 'dart:convert';
import 'package:http/http.dart' as http;

/// Cinemeta (Stremio's public metadata addon) — free movie & series catalogue
/// metadata (posters, backdrops, cast, genres, descriptions). Metadata only;
/// it hosts no video, so it feeds Discover and the source resolver by title.
class CinemetaService {
  static const String _base = 'https://v3-cinemeta.strem.io';
  static final Map<String, dynamic> _cache = {};

  Future<dynamic> _get(String url) async {
    if (_cache.containsKey(url)) return _cache[url];
    final res = await http.get(Uri.parse(url));
    if (res.statusCode != 200) throw Exception('Cinemeta ${res.statusCode}');
    final data = json.decode(res.body);
    _cache[url] = data;
    return data;
  }

  Future<List<CineItem>> top(String type) async {
    try {
      final data = await _get('$_base/catalog/$type/top.json') as Map<String, dynamic>;
      return ((data['metas'] as List?) ?? const [])
          .map((e) => CineItem.fromCatalog(e as Map<String, dynamic>, type))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<CineItem>> search(String type, String query) async {
    try {
      final q = Uri.encodeComponent(query);
      final data = await _get('$_base/catalog/$type/top/search=$q.json') as Map<String, dynamic>;
      return ((data['metas'] as List?) ?? const [])
          .map((e) => CineItem.fromCatalog(e as Map<String, dynamic>, type))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<CineItem?> meta(String type, String id) async {
    try {
      final data = await _get('$_base/meta/$type/$id.json') as Map<String, dynamic>;
      final m = data['meta'] as Map<String, dynamic>?;
      if (m == null) return null;
      return CineItem.fromMeta(m, type);
    } catch (_) {
      return null;
    }
  }
}

class CineItem {
  final String id;
  final String type; // movie | series
  final String name;
  final String? poster;
  final String? background;
  final String? year;
  final String? description;
  final List<String> genres;
  final List<String> cast;
  final String? imdbRating;

  const CineItem({
    required this.id,
    required this.type,
    required this.name,
    this.poster,
    this.background,
    this.year,
    this.description,
    this.genres = const [],
    this.cast = const [],
    this.imdbRating,
  });

  factory CineItem.fromCatalog(Map<String, dynamic> j, String type) => CineItem(
        id: j['id'].toString(),
        type: type,
        name: (j['name'] ?? 'Untitled').toString(),
        poster: j['poster']?.toString(),
        year: (j['releaseInfo'] ?? j['year'])?.toString(),
        imdbRating: j['imdbRating']?.toString(),
      );

  factory CineItem.fromMeta(Map<String, dynamic> j, String type) => CineItem(
        id: j['id'].toString(),
        type: type,
        name: (j['name'] ?? 'Untitled').toString(),
        poster: j['poster']?.toString(),
        background: j['background']?.toString(),
        year: (j['releaseInfo'] ?? j['year'])?.toString(),
        description: j['description']?.toString(),
        genres: ((j['genres'] as List?) ?? const []).map((e) => e.toString()).toList(),
        cast: ((j['cast'] as List?) ?? const []).map((e) => e.toString()).toList(),
        imdbRating: j['imdbRating']?.toString(),
      );

  String? get cleanYear {
    if (year == null) return null;
    final m = RegExp(r'\d{4}').firstMatch(year!);
    return m?.group(0);
  }
}
