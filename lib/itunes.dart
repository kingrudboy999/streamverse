import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Builds an iTunes request URL. On web we route through our same-origin
/// `/api/itunes` proxy so ad/privacy blockers (which commonly block
/// itunes.apple.com) can't stop current-movie data & previews from loading.
Uri _itunesUri(String path) {
  if (kIsWeb) {
    return Uri.base.resolve('/api/itunes').replace(queryParameters: {'path': path});
  }
  return Uri.parse('https://itunes.apple.com$path');
}

/// Current / recent movies via Apple's free iTunes feeds (no API key, CORS-enabled).
/// These titles are copyrighted, so StreamVerse shows posters, details and the
/// official trailer, and links out to Apple TV to watch legally — it does not
/// host or download them.

String hiResArtwork(String url) {
  if (url.isEmpty) return url;
  return url.replaceAll(
    RegExp(r'\d+x\d+bb\.(jpg|png)', caseSensitive: false),
    '600x900bb.jpg',
  );
}

class CurrentMovie {
  final String id;
  final String title;
  final String posterUrl;
  final String? genre;
  final String? year;
  final String? appleUrl;

  const CurrentMovie({
    required this.id,
    required this.title,
    required this.posterUrl,
    this.genre,
    this.year,
    this.appleUrl,
  });
}

class CurrentMovieDetail {
  final String id;
  final String title;
  final String posterUrl;
  final String? description;
  final String? genre;
  final String? year;
  final String? rating;
  final String? trailerUrl;
  final String? appleUrl;
  final DateTime? releaseDate;

  const CurrentMovieDetail({
    required this.id,
    required this.title,
    required this.posterUrl,
    this.description,
    this.genre,
    this.year,
    this.rating,
    this.trailerUrl,
    this.appleUrl,
    this.releaseDate,
  });

  /// Released if there's no date (treat unknown as available) or it's today/past.
  bool get isReleased =>
      releaseDate == null || !releaseDate!.isAfter(DateTime.now());

  int get daysUntilRelease {
    if (releaseDate == null) return 0;
    return (releaseDate!.difference(DateTime.now()).inHours / 24.0).ceil();
  }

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

class ItunesService {
  /// A ranked feed of current top movies, optionally filtered by iTunes genre id.
  Future<List<CurrentMovie>> feed({int? genre, int limit = 100}) async {
    final genrePart = genre != null ? 'genre=$genre/' : '';
    final uri = _itunesUri('/us/rss/topmovies/limit=$limit/${genrePart}json');
    final res = await http.get(uri);
    if (res.statusCode != 200) {
      throw Exception('feed failed (${res.statusCode})');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final raw = data['feed']?['entry'];
    final entries = raw is List ? raw : (raw == null ? const [] : [raw]);
    return entries
        .map<CurrentMovie>((e) => _parseEntry(e as Map<String, dynamic>))
        .where((m) => m.id.isNotEmpty)
        .toList();
  }

  CurrentMovie _parseEntry(Map<String, dynamic> e) {
    final images = e['im:image'] as List?;
    final art = (images != null && images.isNotEmpty)
        ? images.last['label']?.toString() ?? ''
        : '';
    String? link;
    final l = e['link'];
    if (l is List && l.isNotEmpty) {
      link = l.first['attributes']?['href']?.toString();
    } else if (l is Map) {
      link = l['attributes']?['href']?.toString();
    }
    final release = e['im:releaseDate']?['label']?.toString();
    return CurrentMovie(
      id: e['id']?['attributes']?['im:id']?.toString() ?? '',
      title: e['im:name']?['label']?.toString() ?? 'Untitled',
      posterUrl: hiResArtwork(art),
      genre: e['category']?['attributes']?['label']?.toString(),
      year: (release != null && release.length >= 4) ? release.substring(0, 4) : null,
      appleUrl: link,
    );
  }

  /// Search current/catalogue movies (works from end-user browsers; Apple
  /// blocks this endpoint from datacenter IPs, so results may be empty there).
  Future<List<CurrentMovie>> search(String term, {int limit = 40}) async {
    final uri = _itunesUri(
      '/search?term=${Uri.encodeQueryComponent(term)}'
      '&media=movie&entity=movie&limit=$limit&country=us',
    );
    try {
      final res = await http.get(uri);
      if (res.statusCode != 200) return const [];
      final data = json.decode(res.body) as Map<String, dynamic>;
      final results = data['results'] as List? ?? const [];
      return results
          .map<CurrentMovie>((r) {
            final m = r as Map<String, dynamic>;
            final art = (m['artworkUrl100'] ?? m['artworkUrl60'] ?? '').toString();
            final date = m['releaseDate']?.toString();
            return CurrentMovie(
              id: (m['trackId'] ?? '').toString(),
              title: (m['trackName'] ?? 'Untitled').toString(),
              posterUrl: hiResArtwork(art),
              genre: m['primaryGenreName']?.toString(),
              year: (date != null && date.length >= 4) ? date.substring(0, 4) : null,
              appleUrl: m['trackViewUrl']?.toString(),
            );
          })
          .where((m) => m.id.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Full details (synopsis, trailer, rating) for one title.
  Future<CurrentMovieDetail> lookup(String id) async {
    final uri = _itunesUri('/lookup?id=$id&country=us');
    final res = await http.get(uri);
    if (res.statusCode != 200) {
      throw Exception('lookup failed (${res.statusCode})');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final results = data['results'] as List?;
    if (results == null || results.isEmpty) {
      throw Exception('not found');
    }
    final m = results.first as Map<String, dynamic>;
    final art = (m['artworkUrl100'] ?? m['artworkUrl60'] ?? '').toString();
    final date = m['releaseDate']?.toString();
    return CurrentMovieDetail(
      id: id,
      title: (m['trackName'] ?? 'Untitled').toString(),
      posterUrl: hiResArtwork(art),
      description: (m['longDescription'] ?? m['shortDescription'])?.toString(),
      genre: m['primaryGenreName']?.toString(),
      year: (date != null && date.length >= 4) ? date.substring(0, 4) : null,
      rating: m['contentAdvisoryRating']?.toString(),
      trailerUrl: m['previewUrl']?.toString(),
      appleUrl: m['trackViewUrl']?.toString(),
      releaseDate: date != null ? DateTime.tryParse(date) : null,
    );
  }
}

/// Current-movie browse rows (iTunes genre ids).
class CurrentCategory {
  final String title;
  final int? genre;
  const CurrentCategory(this.title, [this.genre]);
}

const List<CurrentCategory> kCurrentCategories = [
  CurrentCategory('Top Movies This Week'),
  CurrentCategory('Action & Adventure', 4401),
  CurrentCategory('Comedy', 4404),
  CurrentCategory('Sci-Fi & Fantasy', 4413),
  CurrentCategory('Drama', 4406),
  CurrentCategory('Horror', 4408),
  CurrentCategory('Kids & Family', 4410),
];
