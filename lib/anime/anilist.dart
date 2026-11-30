import 'dart:convert';
import 'package:http/http.dart' as http;

import 'anime_models.dart';

/// AniList GraphQL provider — free, no API key. The primary, always-on engine
/// for the Anime hub: trending / popular / seasonal / airing / upcoming /
/// top-rated / by-genre discovery, search, details and recommendations.
/// Metadata only (AniList hosts no video) — playback is resolved separately.
class AniListService {
  static const String _endpoint = 'https://graphql.anilist.co';
  static final Map<String, List<AnimeTitle>> _cache = {};

  static const String _mediaFields = '''
    id
    title { romaji english native }
    description(asHtml: false)
    coverImage { extraLarge large color }
    bannerImage
    averageScore
    seasonYear
    season
    genres
    episodes
    duration
    status
    format
    isAdult
    studios(isMain: true) { nodes { name } }
    trailer { id site }
  ''';

  Future<List<AnimeTitle>> _query(
    String cacheKey,
    String filter, {
    Map<String, dynamic> variables = const {},
    int perPage = 24,
  }) async {
    if (_cache.containsKey(cacheKey)) return _cache[cacheKey]!;
    final query = '''
      query (\$page: Int, \$perPage: Int${_varDecls(variables)}) {
        Page(page: \$page, perPage: \$perPage) {
          media(type: ANIME, isAdult: false, $filter) {
            $_mediaFields
          }
        }
      }
    ''';
    try {
      final res = await http.post(
        Uri.parse(_endpoint),
        headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
        body: json.encode({
          'query': query,
          'variables': {'page': 1, 'perPage': perPage, ...variables},
        }),
      );
      if (res.statusCode != 200) return const [];
      final data = json.decode(res.body) as Map<String, dynamic>;
      final media = (((data['data'] ?? {})['Page'] ?? {})['media'] as List?) ?? const [];
      final out = media
          .map((e) => _fromJson(e as Map<String, dynamic>))
          .where((a) => a.title.isNotEmpty)
          .toList();
      if (out.isNotEmpty) _cache[cacheKey] = out;
      return out;
    } catch (_) {
      return const [];
    }
  }

  String _varDecls(Map<String, dynamic> vars) {
    final b = StringBuffer();
    if (vars.containsKey('search')) b.write(', \$search: String');
    if (vars.containsKey('genre')) b.write(', \$genre: String');
    return b.toString();
  }

  Future<List<AnimeTitle>> trending() =>
      _query('trending', 'sort: TRENDING_DESC');

  Future<List<AnimeTitle>> popular() =>
      _query('popular', 'sort: POPULARITY_DESC');

  Future<List<AnimeTitle>> airing() =>
      _query('airing', 'status: RELEASING, sort: POPULARITY_DESC');

  Future<List<AnimeTitle>> upcoming() =>
      _query('upcoming', 'status: NOT_YET_RELEASED, sort: POPULARITY_DESC');

  Future<List<AnimeTitle>> topRated() =>
      _query('toprated', 'sort: SCORE_DESC');

  Future<List<AnimeTitle>> movies() =>
      _query('movies', 'format: MOVIE, sort: POPULARITY_DESC');

  Future<List<AnimeTitle>> series() =>
      _query('series', 'format: TV, sort: POPULARITY_DESC');

  Future<List<AnimeTitle>> classics() =>
      _query('classics', 'sort: SCORE_DESC, seasonYear_lesser: 2005', perPage: 24);

  Future<List<AnimeTitle>> byGenre(String genre, {int perPage = 24}) => _query(
        'genre:$genre',
        'genre: \$genre, sort: POPULARITY_DESC',
        variables: {'genre': genre},
        perPage: perPage,
      );

  Future<List<AnimeTitle>> search(String q) => _query(
        'search:$q',
        'search: \$search, sort: SEARCH_MATCH',
        variables: {'search': q},
      );

  /// Featured banner candidates: trending titles that have a wide banner image.
  Future<List<AnimeTitle>> featured() async {
    final t = await trending();
    final withBanner = t.where((a) => (a.bannerUrl ?? '').isNotEmpty).toList();
    return withBanner.isNotEmpty ? withBanner : t;
  }

  /// Full details + recommendations for one AniList title.
  Future<AniListDetail?> detail(int id) async {
    const q = '''
      query (\$id: Int) {
        Media(id: \$id, type: ANIME) {
          __FIELDS__
          recommendations(sort: RATING_DESC, perPage: 12) {
            nodes { mediaRecommendation { __FIELDS__ } }
          }
          relations {
            edges { relationType node {
              type __FIELDS__
            } }
          }
        }
      }
    ''';
    final query = q.replaceAll('__FIELDS__', _mediaFields);
    try {
      final res = await http.post(
        Uri.parse(_endpoint),
        headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
        body: json.encode({'query': query, 'variables': {'id': id}}),
      );
      if (res.statusCode != 200) return null;
      final data = json.decode(res.body) as Map<String, dynamic>;
      final m = (data['data'] ?? {})['Media'] as Map<String, dynamic>?;
      if (m == null) return null;
      final self = _fromJson(m);
      final recs = <AnimeTitle>[];
      for (final n in ((m['recommendations'] ?? {})['nodes'] as List?) ?? const []) {
        final mr = (n as Map)['mediaRecommendation'];
        if (mr is Map<String, dynamic>) recs.add(_fromJson(mr));
      }
      final related = <AnimeTitle>[];
      for (final e in ((m['relations'] ?? {})['edges'] as List?) ?? const []) {
        final node = (e as Map)['node'];
        if (node is Map<String, dynamic> && node['type'] == 'ANIME') {
          related.add(_fromJson(node));
        }
      }
      return AniListDetail(title: self, recommendations: recs, related: related);
    } catch (_) {
      return null;
    }
  }

  AnimeTitle _fromJson(Map<String, dynamic> j) {
    final titles = j['title'] as Map<String, dynamic>? ?? const {};
    final cover = j['coverImage'] as Map<String, dynamic>? ?? const {};
    final score = j['averageScore'];
    final studios = ((j['studios'] ?? const {})['nodes'] as List?) ?? const [];
    final trailer = j['trailer'] as Map<String, dynamic>?;
    final isYt = trailer != null && (trailer['site'] == 'youtube');
    String? desc = j['description'] as String?;
    desc = desc
        ?.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .trim();
    return AnimeTitle(
      provider: AnimeProvider.anilist,
      id: (j['id']).toString(),
      title: (titles['english'] ?? titles['romaji'] ?? titles['native'] ?? '').toString(),
      titleJapanese: titles['native'] as String?,
      synopsis: (desc?.isEmpty ?? true) ? null : desc,
      posterUrl: (cover['extraLarge'] ?? cover['large']) as String?,
      bannerUrl: j['bannerImage'] as String?,
      score: score is num ? score / 10.0 : null,
      year: j['seasonYear'] as int?,
      genres: ((j['genres'] as List?) ?? const []).map((e) => e.toString()).toList(),
      episodes: j['episodes'] as int?,
      studio: studios.isNotEmpty ? (studios.first as Map)['name'] as String? : null,
      status: j['status'] as String?,
      format: j['format'] as String?,
      trailerYoutubeId: isYt ? trailer['id'] as String? : null,
    );
  }
}

class AniListDetail {
  final AnimeTitle title;
  final List<AnimeTitle> recommendations;
  final List<AnimeTitle> related;
  const AniListDetail({
    required this.title,
    this.recommendations = const [],
    this.related = const [],
  });
}
