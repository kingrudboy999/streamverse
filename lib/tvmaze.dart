import 'dart:convert';
import 'package:http/http.dart' as http;

/// TVmaze integration — free, no-key TV metadata.
///
/// Data & images are provided by TVmaze.com and licensed under CC BY-SA.
/// This is METADATA ONLY — TVmaze does not host video, so nothing here links
/// to streamable movie/episode files.
class TvmazeService {
  static const String base = 'https://api.tvmaze.com';

  /// Simple app-wide in-memory cache (keyed by request URL).
  static final Map<String, dynamic> _cache = {};

  Future<dynamic> _getJson(String url) async {
    if (_cache.containsKey(url)) return _cache[url];
    final res = await http.get(Uri.parse(url));
    if (res.statusCode != 200) {
      throw Exception('TVmaze request failed (${res.statusCode})');
    }
    final data = json.decode(res.body);
    _cache[url] = data;
    return data;
  }

  /// Full-text TV show search.
  Future<List<TvShow>> search(String query) async {
    final data = await _getJson('$base/search/shows?q=${Uri.encodeQueryComponent(query)}');
    return (data as List)
        .map((e) => TvShow.fromJson((e as Map<String, dynamic>)['show'] as Map<String, dynamic>))
        .toList();
  }

  /// One page (250 shows) of the full show index — used for pagination.
  Future<List<TvShow>> showsPage(int page) async {
    final data = await _getJson('$base/shows?page=$page');
    return (data as List)
        .map((e) => TvShow.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<TvShow>> _safePage(int page) async {
    try {
      return await showsPage(page);
    } catch (_) {
      return const [];
    }
  }

  Future<List> _safeList(String url) async {
    try {
      final d = await _getJson(url);
      return d is List ? d : const [];
    } catch (_) {
      return const [];
    }
  }

  /// Highest-rated shows, sampled across several index pages and ranked by
  /// TVmaze rating (so the row is genuinely good, not just the oldest shows).
  Future<List<TvShow>> topRated() async {
    final pages = await Future.wait([_safePage(0), _safePage(1), _safePage(2)]);
    final all = <TvShow>[];
    for (final p in pages) {
      all.addAll(p);
    }
    final rated = all.where((s) => s.rating != null && s.rating! >= 7.5).toList()
      ..sort((a, b) => b.rating!.compareTo(a.rating!));
    final seen = <int>{};
    final out = <TvShow>[];
    for (final s in rated) {
      if (seen.add(s.id)) out.add(s);
      if (out.length >= 40) break;
    }
    return out.isEmpty ? all.take(40).toList() : out;
  }

  /// Shows airing on a given day — broadcast TV ([country]) *and* streaming/web
  /// premieres (Netflix, Prime, etc.), merged and de-duplicated.
  Future<List<TvShow>> schedule({String country = 'US', String? date}) async {
    final d = date ?? DateTime.now().toIso8601String().substring(0, 10);
    final results = await Future.wait([
      _safeList('$base/schedule?country=$country&date=$d'),
      _safeList('$base/schedule/web?date=$d'),
    ]);
    final seen = <int>{};
    final shows = <TvShow>[];
    for (final list in results) {
      for (final item in list) {
        final m = item as Map<String, dynamic>;
        final showJson =
            m['show'] ?? (m['_embedded'] as Map<String, dynamic>?)?['show'];
        if (showJson is Map<String, dynamic>) {
          final s = TvShow.fromJson(showJson);
          if (seen.add(s.id)) shows.add(s);
        }
      }
    }
    return shows;
  }

  /// Full details for a show, with cast, crew, seasons and episodes in one call.
  Future<TvShowDetail> getDetail(int id) async {
    final data = await _getJson(
            '$base/shows/$id?embed[]=cast&embed[]=crew&embed[]=seasons&embed[]=episodes&embed[]=nextepisode')
        as Map<String, dynamic>;
    final show = TvShow.fromJson(data);
    final embedded = (data['_embedded'] as Map<String, dynamic>?) ?? const {};
    final nextJson = embedded['nextepisode'];
    final nextEpisode = nextJson is Map<String, dynamic>
        ? TvEpisode.fromJson(nextJson)
        : null;

    final cast = ((embedded['cast'] as List?) ?? const [])
        .map((e) => TvCast.fromJson(e as Map<String, dynamic>))
        .toList();
    final crew = ((embedded['crew'] as List?) ?? const [])
        .map((e) => TvCrew.fromJson(e as Map<String, dynamic>))
        .toList();
    final seasons = ((embedded['seasons'] as List?) ?? const [])
        .map((e) => TvSeason.fromJson(e as Map<String, dynamic>))
        .toList();
    final episodes = ((embedded['episodes'] as List?) ?? const [])
        .map((e) => TvEpisode.fromJson(e as Map<String, dynamic>))
        .toList();

    return TvShowDetail(
        show: show,
        cast: cast,
        crew: crew,
        seasons: seasons,
        episodes: episodes,
        nextEpisode: nextEpisode);
  }
}

String? cleanSummary(String? html) {
  if (html == null) return null;
  final text = html
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return text.isEmpty ? null : text;
}

class TvShow {
  final int id;
  final String name;
  final List<String> genres;
  final double? rating;
  final String? premiered;
  final String? network;
  final String? status;
  final String? summary;
  final String? imageMedium;
  final String? imageOriginal;
  final String? officialSite;
  final String? language;
  final String? scheduleTime;
  final List<String> scheduleDays;

  const TvShow({
    required this.id,
    required this.name,
    this.genres = const [],
    this.rating,
    this.premiered,
    this.network,
    this.status,
    this.summary,
    this.imageMedium,
    this.imageOriginal,
    this.officialSite,
    this.language,
    this.scheduleTime,
    this.scheduleDays = const [],
  });

  String? get year =>
      (premiered != null && premiered!.length >= 4) ? premiered!.substring(0, 4) : null;

  String get tvmazeUrl => 'https://www.tvmaze.com/shows/$id';

  factory TvShow.fromJson(Map<String, dynamic> j) {
    final image = j['image'] as Map<String, dynamic>?;
    final network = (j['network'] ?? j['webChannel']) as Map<String, dynamic>?;
    final rating = (j['rating'] as Map<String, dynamic>?)?['average'];
    final schedule = j['schedule'] as Map<String, dynamic>?;
    return TvShow(
      id: j['id'] as int,
      name: (j['name'] ?? 'Untitled').toString(),
      genres: ((j['genres'] as List?) ?? const []).map((e) => e.toString()).toList(),
      rating: rating is num ? rating.toDouble() : null,
      premiered: j['premiered']?.toString(),
      network: network?['name']?.toString(),
      status: j['status']?.toString(),
      summary: cleanSummary(j['summary']?.toString()),
      imageMedium: image?['medium']?.toString(),
      imageOriginal: image?['original']?.toString(),
      officialSite: j['officialSite']?.toString(),
      language: j['language']?.toString(),
      scheduleTime: schedule?['time']?.toString(),
      scheduleDays:
          ((schedule?['days'] as List?) ?? const []).map((e) => e.toString()).toList(),
    );
  }
}

class TvCast {
  final String personName;
  final String? personImage;
  final String characterName;

  const TvCast({required this.personName, this.personImage, required this.characterName});

  factory TvCast.fromJson(Map<String, dynamic> j) {
    final person = j['person'] as Map<String, dynamic>?;
    final character = j['character'] as Map<String, dynamic>?;
    final img = (person?['image'] as Map<String, dynamic>?);
    return TvCast(
      personName: person?['name']?.toString() ?? '',
      personImage: img?['medium']?.toString(),
      characterName: character?['name']?.toString() ?? '',
    );
  }
}

class TvCrew {
  final String job;
  final String personName;
  final String? personImage;
  const TvCrew({required this.job, required this.personName, this.personImage});

  factory TvCrew.fromJson(Map<String, dynamic> j) {
    final person = j['person'] as Map<String, dynamic>?;
    final img = person?['image'] as Map<String, dynamic>?;
    return TvCrew(
      job: (j['type'] ?? 'Crew').toString(),
      personName: person?['name']?.toString() ?? '',
      personImage: img?['medium']?.toString(),
    );
  }
}

class TvSeason {
  final int number;
  final int? episodeCount;
  final String? premiereDate;

  const TvSeason({required this.number, this.episodeCount, this.premiereDate});

  factory TvSeason.fromJson(Map<String, dynamic> j) => TvSeason(
        number: (j['number'] as int?) ?? 0,
        episodeCount: j['episodeOrder'] as int?,
        premiereDate: j['premiereDate']?.toString(),
      );
}

class TvEpisode {
  final int season;
  final int number;
  final String name;
  final String? summary;
  final String? image;
  final String? airdate;
  final int? runtime;
  final double? rating;

  const TvEpisode({
    required this.season,
    required this.number,
    required this.name,
    this.summary,
    this.image,
    this.airdate,
    this.runtime,
    this.rating,
  });

  factory TvEpisode.fromJson(Map<String, dynamic> j) {
    final image = j['image'] as Map<String, dynamic>?;
    final rating = (j['rating'] as Map<String, dynamic>?)?['average'];
    return TvEpisode(
      season: (j['season'] as int?) ?? 1,
      number: (j['number'] as int?) ?? 0,
      name: (j['name'] ?? 'Episode').toString(),
      summary: cleanSummary(j['summary']?.toString()),
      image: image?['medium']?.toString() ?? image?['original']?.toString(),
      airdate: j['airdate']?.toString(),
      runtime: j['runtime'] as int?,
      rating: rating is num ? rating.toDouble() : null,
    );
  }
}

class TvShowDetail {
  final TvShow show;
  final List<TvCast> cast;
  final List<TvCrew> crew;
  final List<TvSeason> seasons;
  final List<TvEpisode> episodes;
  final TvEpisode? nextEpisode;

  const TvShowDetail({
    required this.show,
    required this.cast,
    this.crew = const [],
    required this.seasons,
    required this.episodes,
    this.nextEpisode,
  });
}
