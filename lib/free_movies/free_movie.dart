import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../media.dart';

/// A free, public-domain movie with a direct, playable & downloadable MP4.
///
/// Everything here is public-domain / openly licensed (Internet Archive,
/// Wikimedia, Blender open movies), so it can be legally streamed and saved
/// offline with no API key or auth.
class FreeMovie {
  final String title;
  final String year;
  final String genre;

  /// Full poster URL as supplied by the source.
  final String poster;

  final String? description;

  /// A direct, ready-to-play MP4 URL (used by the hardcoded featured titles).
  final String? directMp4;

  /// Internet Archive item identifier (dynamic catalogue + archive featured).
  final String? archiveId;

  /// Known file name inside an archive item (set for hardcoded archive titles
  /// so no extra metadata lookup is needed).
  final String? archiveFile;

  const FreeMovie({
    required this.title,
    required this.year,
    required this.genre,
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
  /// URL for the in-app player (web-proxied for archive.org to satisfy CORS).
  final String streamUrl;

  /// Direct source URL for downloading (archive.org 302-redirects to its CDN;
  /// the player and downloader both follow redirects automatically).
  final String downloadUrl;

  final String fileName;
  const PlayableSource({
    required this.streamUrl,
    required this.downloadUrl,
    required this.fileName,
  });
}

/// Catalogue of free movies: a hardcoded featured set plus a live, key-less
/// Internet Archive feed, with on-demand resolution of the real .mp4 file.
class FreeMoviesCatalog {
  static const String _base = 'https://archive.org';

  /// Hardcoded featured public-domain movies — instant playback & download.
  static const List<FreeMovie> featured = [
    FreeMovie(
      title: 'Night of the Living Dead',
      year: '1968',
      genre: 'Horror, Sci-Fi',
      poster: 'https://archive.org/services/img/night_of_the_living_dead',
      archiveId: 'night_of_the_living_dead',
      archiveFile: 'night_of_the_living_dead_512kb.mp4',
      directMp4:
          'https://archive.org/download/night_of_the_living_dead/night_of_the_living_dead_512kb.mp4',
    ),
    FreeMovie(
      title: 'Charade',
      year: '1963',
      genre: 'Thriller, Romance',
      poster: 'https://archive.org/services/img/Charade_1963',
      archiveId: 'Charade_1963',
      archiveFile: 'Charade_1963_512kb.mp4',
      directMp4:
          'https://archive.org/download/Charade_1963/Charade_1963_512kb.mp4',
    ),
    FreeMovie(
      title: 'House on Haunted Hill',
      year: '1959',
      genre: 'Horror, Mystery',
      poster: 'https://archive.org/services/img/House_on_Haunted_Hill_1959',
      archiveId: 'House_on_Haunted_Hill_1959',
      archiveFile: 'House_on_Haunted_Hill_1959_512kb.mp4',
      directMp4:
          'https://archive.org/download/House_on_Haunted_Hill_1959/House_on_Haunted_Hill_1959_512kb.mp4',
    ),
    FreeMovie(
      title: 'Plan 9 from Outer Space',
      year: '1959',
      genre: 'Sci-Fi, Horror',
      poster: 'https://archive.org/services/img/Plan_9_from_Outer_Space_1959',
      archiveId: 'Plan_9_from_Outer_Space_1959',
      archiveFile: 'Plan_9_from_Outer_Space_1959_512kb.mp4',
      directMp4:
          'https://archive.org/download/Plan_9_from_Outer_Space_1959/Plan_9_from_Outer_Space_1959_512kb.mp4',
    ),
    FreeMovie(
      title: 'The Little Shop of Horrors',
      year: '1960',
      genre: 'Comedy, Horror',
      poster: 'https://archive.org/services/img/TheLittleShopOfHorrors1960',
      archiveId: 'TheLittleShopOfHorrors1960',
      archiveFile: 'TheLittleShopOfHorrors1960_512kb.mp4',
      directMp4:
          'https://archive.org/download/TheLittleShopOfHorrors1960/TheLittleShopOfHorrors1960_512kb.mp4',
    ),
    FreeMovie(
      title: 'Nosferatu',
      year: '1922',
      genre: 'Horror, Classic',
      poster: 'https://archive.org/services/img/Nosferatu_1922',
      archiveId: 'Nosferatu_1922',
      archiveFile: 'Nosferatu_1922_512kb.mp4',
      directMp4:
          'https://archive.org/download/Nosferatu_1922/Nosferatu_1922_512kb.mp4',
    ),
    FreeMovie(
      title: 'His Girl Friday',
      year: '1940',
      genre: 'Comedy, Drama',
      poster: 'https://archive.org/services/img/His_Girl_Friday',
      archiveId: 'His_Girl_Friday',
      archiveFile: 'His_Girl_Friday_512kb.mp4',
      directMp4:
          'https://archive.org/download/His_Girl_Friday/His_Girl_Friday_512kb.mp4',
    ),
    FreeMovie(
      title: 'Carnival of Souls',
      year: '1962',
      genre: 'Horror, Psychological',
      poster: 'https://archive.org/services/img/Carnival_of_Souls',
      archiveId: 'Carnival_of_Souls',
      archiveFile: 'Carnival_of_Souls_512kb.mp4',
      directMp4:
          'https://archive.org/download/Carnival_of_Souls/Carnival_of_Souls_512kb.mp4',
    ),
    FreeMovie(
      title: 'D.O.A.',
      year: '1950',
      genre: 'Film Noir, Thriller',
      poster: 'https://archive.org/services/img/DOA_1949',
      archiveId: 'DOA_1949',
      archiveFile: 'DOA_1949_512kb.mp4',
      directMp4: 'https://archive.org/download/DOA_1949/DOA_1949_512kb.mp4',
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

  /// Live, key-less feed of hundreds more free downloadable MP4 movies.
  Future<List<FreeMovie>> fetch({int page = 1, int rows = 40}) async {
    final q =
        'collection:feature_films AND mediatype:movies AND format:MPEG4';
    final buf = StringBuffer('q=${Uri.encodeQueryComponent(q)}');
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
        .map((d) => _fromDoc(d as Map<String, dynamic>))
        .where((m) => m.archiveId != null)
        .toList();
  }

  FreeMovie _fromDoc(Map<String, dynamic> d) {
    final id = d['identifier']?.toString();
    final year = d['year']?.toString();
    return FreeMovie(
      title: _first(d['title']) ?? id ?? 'Untitled',
      year: (year != null && year.length >= 4) ? year.substring(0, 4) : '',
      genre: 'Feature Film',
      poster: id != null ? 'https://archive.org/services/img/$id' : '',
      description: _clean(_first(d['description'])),
      archiveId: id,
    );
  }

  /// Resolves the direct, playable/downloadable .mp4 for a movie.
  ///
  /// Hardcoded titles return immediately. Dynamic items fetch
  /// `/metadata/<id>` and pick an MP4 file, preferring the fast 512Kb MPEG4
  /// encode for mobile streaming/downloading.
  Future<PlayableSource> resolve(FreeMovie movie) async {
    // Known archive file (hardcoded archive titles).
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
    // Dynamic archive item: resolve the best .mp4 from metadata.
    final id = movie.archiveId!;
    final res = await http.get(Uri.parse('$_base/metadata/$id'));
    if (res.statusCode != 200) {
      throw Exception('Could not resolve video (${res.statusCode})');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final files = (data['files'] as List?) ?? const [];
    final name = _pickMp4(files);
    if (name == null) {
      throw Exception('No downloadable MP4 found for this title.');
    }
    return PlayableSource(
      streamUrl: streamUrl(id, name),
      downloadUrl: downloadUrl(id, name),
      fileName: name,
    );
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
      } else if (format == 'MPEG4' || format.contains('MPEG4')) {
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
