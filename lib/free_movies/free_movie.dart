import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../media.dart';
import '../models/video_quality.dart';

/// A free, public-domain movie with a direct, playable & downloadable MP4.
///
/// Everything here is public-domain / openly licensed (Internet Archive,
/// Wikimedia, Blender open movies), so it can be legally streamed and saved
/// offline with no API key or auth.
class FreeMovie {
  final String title;
  final String year;
  final String genre;
  final String category;

  /// Full poster URL as supplied by the source.
  final String poster;

  final String? description;

  /// A direct, ready-to-play MP4 URL (used for external open-movie titles).
  final String? directMp4;

  /// Internet Archive item identifier. When set (and [archiveFile] is null) the
  /// real .mp4 is resolved from the item's metadata on open, so it always
  /// points at a file that actually exists.
  final String? archiveId;

  /// Optional known file name inside an archive item.
  final String? archiveFile;

  const FreeMovie({
    required this.title,
    required this.year,
    required this.genre,
    this.category = 'Movies',
    required this.poster,
    this.description,
    this.directMp4,
    this.archiveId,
    this.archiveFile,
  });

  /// Poster to display. On web, archive.org images lack CORS headers (which
  /// CanvasKit needs), so route those through our same-origin proxy.
  String get posterDisplay {
    if (kIsWeb && archiveId != null && poster.contains('archive.org/services/img')) {
      return posterUrl(archiveId!);
    }
    return poster;
  }
}

/// A resolved, directly playable/downloadable source for a [FreeMovie].
class PlayableSource {
  final String streamUrl;
  final String downloadUrl;
  final String fileName;

  /// Alternate qualities (highest first); empty when only one is available.
  final List<VideoQuality> qualities;

  /// Subtitle file URL (.vtt/.srt) if the item ships one.
  final String? subtitleUrl;

  const PlayableSource({
    required this.streamUrl,
    required this.downloadUrl,
    required this.fileName,
    this.qualities = const [],
    this.subtitleUrl,
  });
}

/// The category tabs in the Free Movies catalogue, each with its own live,
/// key-less Internet Archive query.
enum CatalogCategory {
  all(
    'All',
    'collection:feature_films AND mediatype:movies AND format:MPEG4',
  ),
  anime(
    'Anime',
    '(subject:anime OR collection:animationandcartoons) AND mediatype:movies AND format:MPEG4',
  ),
  chinese(
    'Chinese',
    '(language:Chinese OR subject:"chinese cinema" OR subject:"kung fu") AND mediatype:movies AND format:MPEG4',
  ),
  korean(
    'Korean',
    '(language:Korean OR subject:"korean cinema" OR subject:"korean movie") AND mediatype:movies AND format:MPEG4',
  );

  final String label;
  final String query;
  const CatalogCategory(this.label, this.query);
}

/// Catalogue of free movies: hardcoded, verified featured sets per category
/// plus live, key-less Internet Archive feeds, with on-demand resolution of the
/// real .mp4 file.
class FreeMoviesCatalog {
  static const String _base = 'https://archive.org';

  // Poster helper for a verified archive id.
  static String _img(String id) => 'https://archive.org/services/img/$id';

  /// General featured public-domain movies (verified live on Internet Archive).
  static const List<FreeMovie> featured = [
    FreeMovie(
      title: 'Night of the Living Dead',
      year: '1968',
      genre: 'Horror, Sci-Fi',
      poster: 'https://archive.org/services/img/night_of_the_living_dead_dvd',
      archiveId: 'night_of_the_living_dead_dvd',
    ),
    FreeMovie(
      title: 'Charade',
      year: '1963',
      genre: 'Thriller, Romance',
      poster: 'https://archive.org/services/img/turner_video_341',
      archiveId: 'turner_video_341',
    ),
    FreeMovie(
      title: 'House on Haunted Hill',
      year: '1959',
      genre: 'Horror, Mystery',
      poster: 'https://archive.org/services/img/house_on_haunted_hill_ipod',
      archiveId: 'house_on_haunted_hill_ipod',
    ),
    FreeMovie(
      title: 'Plan 9 from Outer Space',
      year: '1959',
      genre: 'Sci-Fi, Horror',
      poster: 'https://archive.org/services/img/plan-9-from-outer-space_202009',
      archiveId: 'plan-9-from-outer-space_202009',
    ),
    FreeMovie(
      title: 'The Little Shop of Horrors',
      year: '1960',
      genre: 'Comedy, Horror',
      poster: 'https://archive.org/services/img/TheLittleShopOfHorrors1960',
      archiveId: 'TheLittleShopOfHorrors1960',
    ),
    FreeMovie(
      title: 'Nosferatu',
      year: '1922',
      genre: 'Horror, Classic',
      poster: 'https://archive.org/services/img/Nosferatu1922',
      archiveId: 'Nosferatu1922',
    ),
    FreeMovie(
      title: 'His Girl Friday',
      year: '1940',
      genre: 'Comedy, Drama',
      poster: 'https://archive.org/services/img/his_girl_friday',
      archiveId: 'his_girl_friday',
    ),
    FreeMovie(
      title: 'Carnival of Souls',
      year: '1962',
      genre: 'Horror, Psychological',
      poster: 'https://archive.org/services/img/CarnivalofSouls',
      archiveId: 'CarnivalofSouls',
    ),
    FreeMovie(
      title: 'D.O.A.',
      year: '1950',
      genre: 'Film Noir, Thriller',
      poster: 'https://archive.org/services/img/DOA1950',
      archiveId: 'DOA1950',
    ),
    FreeMovie(
      title: 'Big Buck Bunny',
      year: '2008',
      genre: 'Animation, Comedy',
      poster:
          'https://upload.wikimedia.org/wikipedia/commons/c/c5/Big_buck_bunny_poster_big.jpg',
      directMp4:
          'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    ),
    FreeMovie(
      title: 'Elephants Dream',
      year: '2006',
      genre: 'Animation, Sci-Fi',
      poster:
          'https://upload.wikimedia.org/wikipedia/commons/e/e8/Elephants_Dream_s5_both.jpg',
      directMp4:
          'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
    ),
  ];

  /// Featured Anime & classic Japanese animation (verified).
  static const List<FreeMovie> featuredAnime = [
    FreeMovie(
      title: "Momotaro's Divine Sea Warriors",
      year: '1944',
      genre: 'Anime, Classic',
      category: 'Anime',
      poster: 'https://archive.org/services/img/momotaro-sacred-sailors',
      archiveId: 'momotaro-sacred-sailors',
    ),
    FreeMovie(
      title: 'Momotaro no Umiwashi (Sea Eagles)',
      year: '1943',
      genre: 'Anime, Classic',
      category: 'Anime',
      poster: 'https://archive.org/services/img/momotaro-no-umiwashi-1943',
      archiveId: 'momotaro-no-umiwashi-1943',
    ),
    FreeMovie(
      title: 'Sintel (Open Fantasy Animation)',
      year: '2010',
      genre: 'Animation, Fantasy',
      category: 'Anime',
      poster:
          'https://upload.wikimedia.org/wikipedia/commons/8/8f/Sintel_poster.jpg',
      directMp4:
          'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/Sintel.mp4',
    ),
  ];

  /// Featured Chinese classics (verified).
  static const List<FreeMovie> featuredChinese = [
    FreeMovie(
      title: 'Spring in a Small Town (小城之春)',
      year: '1948',
      genre: 'Drama, Classic',
      category: 'Chinese',
      poster: 'https://archive.org/services/img/spring_in_a_small_town',
      archiveId: 'spring_in_a_small_town',
    ),
    FreeMovie(
      title: 'Street Angel (馬路天使)',
      year: '1937',
      genre: 'Drama, Classic',
      category: 'Chinese',
      poster: 'https://archive.org/services/img/street_angel',
      archiveId: 'street_angel',
    ),
    FreeMovie(
      title: 'Princess Iron Fan (鐵扇公主)',
      year: '1941',
      genre: 'Animation, Fantasy',
      category: 'Chinese',
      poster: 'https://archive.org/services/img/princess_iron_fan',
      archiveId: 'princess_iron_fan',
    ),
  ];

  /// Featured Korean classics (verified).
  static const List<FreeMovie> featuredKorean = [
    FreeMovie(
      title: 'The Housemaid (하녀)',
      year: '1960',
      genre: 'Thriller, Classic',
      category: 'Korean',
      poster: 'https://archive.org/services/img/the-housemaid-1960',
      archiveId: 'the-housemaid-1960',
    ),
  ];

  static List<FreeMovie> featuredFor(CatalogCategory c) {
    switch (c) {
      case CatalogCategory.anime:
        return featuredAnime;
      case CatalogCategory.chinese:
        return featuredChinese;
      case CatalogCategory.korean:
        return featuredKorean;
      case CatalogCategory.all:
        return featured;
    }
  }

  /// Live, key-less feed for a category (hundreds of downloadable MP4s).
  Future<List<FreeMovie>> fetchCategory(
    CatalogCategory category, {
    int page = 1,
    int rows = 30,
  }) =>
      _fetchQuery(category.query, category.label, page: page, rows: rows);

  /// Backwards-compatible general feed.
  Future<List<FreeMovie>> fetch({int page = 1, int rows = 40}) =>
      _fetchQuery(CatalogCategory.all.query, 'Movies', page: page, rows: rows);

  /// Looks for a free, public-domain MP4 of a specific title on the archive.
  Future<List<FreeMovie>> searchArchive(String title, {int rows = 6}) =>
      _fetchQuery(
        'title:("$title") AND mediatype:movies AND format:MPEG4',
        'Movies',
        rows: rows,
      );

  /// Like [searchArchive] but constrained to curated public-domain collections,
  /// so it never surfaces pirated uploads of new commercial films.
  Future<List<FreeMovie>> searchPublicDomain(String title, {int rows = 4}) =>
      _fetchQuery(
        'title:("$title") AND mediatype:movies AND format:MPEG4 AND '
        'collection:(feature_films OR silent_films OR classic_tv OR '
        'animationandcartoons OR scifi_horror OR film_noir OR '
        'classic_cartoons OR more_animation)',
        'Movies',
        rows: rows,
      );

  Future<List<FreeMovie>> _fetchQuery(
    String query,
    String categoryLabel, {
    int page = 1,
    int rows = 30,
  }) async {
    final buf = StringBuffer('q=${Uri.encodeQueryComponent(query)}');
    for (final f in ['identifier', 'title', 'description', 'year', 'downloads']) {
      buf.write('&fl[]=$f');
    }
    buf
      ..write('&sort[]=${Uri.encodeQueryComponent('downloads desc')}')
      ..write('&rows=$rows&page=$page&output=json');

    final uri = Uri.parse('$_base/advancedsearch.php?$buf');
    final res = await http.get(uri);
    if (res.statusCode != 200) {
      throw Exception('Catalogue failed (${res.statusCode})');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final docs = (data['response']?['docs'] as List?) ?? const [];
    return docs
        .map((d) => _fromDoc(d as Map<String, dynamic>, categoryLabel))
        .where((m) => m.archiveId != null && !_looksRepackaged(m.title))
        .toList();
  }

  /// Filters out obvious copyrighted re-encodes that get uploaded to the
  /// archive (we only want genuine public-domain / openly-licensed titles).
  bool _looksRepackaged(String title) {
    final t = title.toLowerCase();
    const bad = [
      '1080p', '720p', '480p', 'x264', 'x265', 'hevc', 'webdl', 'web-dl',
      'webrip', 'bluray', 'blu-ray', 'hdrip', 'dvdrip', 'hardcoded', 'yts',
      'yify', 'aac', 'hdtv', 'brrip', 'camrip',
    ];
    return bad.any(t.contains);
  }

  FreeMovie _fromDoc(Map<String, dynamic> d, String categoryLabel) {
    final id = d['identifier']?.toString();
    final year = d['year']?.toString();
    return FreeMovie(
      title: _first(d['title']) ?? id ?? 'Untitled',
      year: (year != null && year.length >= 4) ? year.substring(0, 4) : '',
      genre: categoryLabel,
      category: categoryLabel,
      poster: id != null ? _img(id) : '',
      description: _clean(_first(d['description'])),
      archiveId: id,
    );
  }

  /// Resolves the direct, playable/downloadable .mp4 for a movie.
  Future<PlayableSource> resolve(FreeMovie movie) async {
    // Known archive file (rare; most featured items resolve from metadata).
    if (movie.archiveId != null && movie.archiveFile != null) {
      return PlayableSource(
        streamUrl: streamUrl(movie.archiveId!, movie.archiveFile!),
        downloadUrl: downloadUrl(movie.archiveId!, movie.archiveFile!),
        fileName: movie.archiveFile!,
      );
    }
    // Direct external MP4 (Blender open movies etc.).
    if (movie.archiveId == null && movie.directMp4 != null) {
      final name = _fileNameFrom(movie.directMp4!, movie.title);
      return PlayableSource(
        streamUrl: movie.directMp4!,
        downloadUrl: movie.directMp4!,
        fileName: name,
      );
    }
    // Archive item: resolve the best .mp4 from metadata.
    final id = movie.archiveId!;
    final res = await http.get(Uri.parse('$_base/metadata/$id'));
    if (res.statusCode != 200) {
      throw Exception('Could not resolve video (${res.statusCode})');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    if (data['is_dark'] == true) {
      throw Exception('This title is no longer available.');
    }
    final files = (data['files'] as List?) ?? const [];
    final name = _pickMp4(files);
    if (name == null) {
      throw Exception('No downloadable MP4 found for this title.');
    }
    return PlayableSource(
      streamUrl: streamUrl(id, name),
      downloadUrl: downloadUrl(id, name),
      fileName: name,
      qualities: _buildQualities(id, files),
      subtitleUrl: _pickSubtitle(id, files),
    );
  }

  /// All playable MP4 variants as selectable qualities (highest first).
  List<VideoQuality> _buildQualities(String id, List<dynamic> files) {
    final out = <VideoQuality>[];
    final seen = <String>{};
    final entries = <MapEntry<int, VideoQuality>>[];
    for (final raw in files) {
      final f = raw as Map<String, dynamic>;
      final n = f['name']?.toString() ?? '';
      if (!n.toLowerCase().endsWith('.mp4')) continue;
      final h = int.tryParse(f['height']?.toString() ?? '');
      final format = f['format']?.toString() ?? '';
      String label;
      int rank;
      if (h != null && h > 0) {
        label = '${h}p';
        rank = h;
      } else if (format.contains('512')) {
        label = 'Data saver';
        rank = 1;
      } else {
        label = 'Standard';
        rank = 100;
      }
      if (seen.contains(label)) continue;
      seen.add(label);
      entries.add(MapEntry(rank, VideoQuality(label: label, url: streamUrl(id, n))));
    }
    entries.sort((a, b) => b.key.compareTo(a.key));
    out.addAll(entries.map((e) => e.value));
    return out;
  }

  /// First subtitle file (.vtt/.srt) for the item, or null.
  String? _pickSubtitle(String id, List<dynamic> files) {
    for (final raw in files) {
      final n = (raw as Map<String, dynamic>)['name']?.toString() ?? '';
      final l = n.toLowerCase();
      if (l.endsWith('.vtt') || l.endsWith('.srt')) return streamUrl(id, n);
    }
    return null;
  }

  /// Chooses an MP4 file, preferring the 512Kb MPEG4 encode, then any MPEG4,
  /// then any *.mp4.
  String? _pickMp4(List<dynamic> files) {
    String? any512;
    String? anyMpeg4;
    String? anyMp4;
    for (final raw in files) {
      final f = raw as Map<String, dynamic>;
      final name = f['name']?.toString() ?? '';
      if (!name.toLowerCase().endsWith('.mp4')) continue;
      final format = (f['format']?.toString() ?? '');
      if (format == '512Kb MPEG4') {
        any512 ??= name;
      } else if (format.contains('MPEG4')) {
        anyMpeg4 ??= name;
      }
      anyMp4 ??= name;
    }
    return any512 ?? anyMpeg4 ?? anyMp4;
  }

  String _fileNameFrom(String url, String fallbackTitle) {
    try {
      final seg = Uri.parse(url).pathSegments;
      if (seg.isNotEmpty && seg.last.toLowerCase().endsWith('.mp4')) {
        return seg.last;
      }
    } catch (_) {}
    return '${fallbackTitle.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.mp4';
  }
}

String? _first(dynamic v) {
  if (v == null) return null;
  if (v is String) return v.trim().isEmpty ? null : v.trim();
  if (v is List && v.isNotEmpty) return v.first.toString().trim();
  return v.toString();
}

String? _clean(String? input) {
  if (input == null) return null;
  final t = input
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return t.isEmpty ? null : t;
}
