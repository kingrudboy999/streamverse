import 'dart:convert';
import 'package:http/http.dart' as http;

/// Jikan (MyAnimeList) — free, no-key anime metadata. Metadata only: Jikan does
/// not host anime episodes, so this feeds Discover, not the playable catalogue.
class JikanService {
  static const String _base = 'https://api.jikan.moe/v4';
  static final Map<String, List<Anime>> _cache = {};

  Future<List<Anime>> _list(String url, String cacheKey) async {
    if (_cache.containsKey(cacheKey)) return _cache[cacheKey]!;
    try {
      final res = await http.get(Uri.parse(url));
      if (res.statusCode != 200) return const [];
      final data = json.decode(res.body) as Map<String, dynamic>;
      final items = (data['data'] as List?) ?? const [];
      final out = items
          .map((e) => Anime.fromJson(e as Map<String, dynamic>))
          .where((a) => a.id != 0)
          .toList();
      _cache[cacheKey] = out;
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<List<Anime>> top() => _list('$_base/top/anime?limit=24', 'top');
  Future<List<Anime>> seasonNow() => _list('$_base/seasons/now?limit=24&sfw=true', 'now');
  Future<List<Anime>> search(String q) =>
      _list('$_base/anime?q=${Uri.encodeQueryComponent(q)}&limit=24&sfw=true', 'q:$q');
}

String? _strip(String? s) {
  if (s == null) return null;
  final t = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.isEmpty ? null : t;
}

class Anime {
  final int id;
  final String title;
  final String? imageUrl;
  final String? synopsis;
  final double? score;
  final List<String> genres;
  final String? year;
  final int? episodes;
  final String? type;
  final String? status;

  const Anime({
    required this.id,
    required this.title,
    this.imageUrl,
    this.synopsis,
    this.score,
    this.genres = const [],
    this.year,
    this.episodes,
    this.type,
    this.status,
  });

  factory Anime.fromJson(Map<String, dynamic> j) {
    final images = j['images'] as Map<String, dynamic>?;
    final jpg = images?['jpg'] as Map<String, dynamic>?;
    final score = j['score'];
    String? year;
    if (j['year'] != null) {
      year = j['year'].toString();
    } else {
      final aired = j['aired'] as Map<String, dynamic>?;
      final prop = aired?['prop'] as Map<String, dynamic>?;
      final from = prop?['from'] as Map<String, dynamic>?;
      if (from?['year'] != null) year = from!['year'].toString();
    }
    return Anime(
      id: (j['mal_id'] as int?) ?? 0,
      title: (j['title_english'] ?? j['title'] ?? 'Untitled').toString(),
      imageUrl: (jpg?['large_image_url'] ?? jpg?['image_url'])?.toString(),
      synopsis: _strip(j['synopsis']?.toString()),
      score: score is num ? score.toDouble() : null,
      genres: ((j['genres'] as List?) ?? const [])
          .map((g) => (g as Map<String, dynamic>)['name'].toString())
          .toList(),
      year: year,
      episodes: j['episodes'] as int?,
      type: j['type']?.toString(),
      status: j['status']?.toString(),
    );
  }
}
