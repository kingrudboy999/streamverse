import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config.dart';
import 'free_movie.dart';

/// Loads your own full-movie catalogue from [kCustomCatalogUrl] (a JSON feed),
/// so any .mp4 you add there appears in StreamVerse with working Watch/Download
/// — no app code changes needed.
class CustomCatalog {
  static List<FreeMovie>? _cache;

  /// Returns the parsed custom movies (empty when no URL is configured).
  Future<List<FreeMovie>> fetch() async {
    if (kCustomCatalogUrl.trim().isEmpty) return const [];
    if (_cache != null) return _cache!;
    try {
      final res = await http.get(Uri.parse(kCustomCatalogUrl));
      if (res.statusCode != 200) return const [];
      final decoded = json.decode(res.body);
      final List list = decoded is List
          ? decoded
          : (decoded is Map
              ? (decoded['items'] ?? decoded['movies'] ?? decoded['results'] ?? const [])
              : const []);
      final out = <FreeMovie>[];
      for (final e in list) {
        if (e is! Map) continue;
        final m = e.cast<String, dynamic>();
        final url = (m['mp4Url'] ?? m['mp4'] ?? m['url'])?.toString();
        if (url == null || url.isEmpty) continue;
        final category = (m['category'] ?? 'Movies').toString();
        out.add(FreeMovie(
          title: (m['title'] ?? 'Untitled').toString(),
          year: (m['year'] ?? '').toString(),
          genre: category,
          category: category,
          poster: (m['posterUrl'] ?? m['poster'] ?? '').toString(),
          description: m['description']?.toString(),
          directMp4: url,
        ));
      }
      _cache = out;
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// Custom movies whose title contains [query] (case-insensitive).
  Future<List<FreeMovie>> search(String query) async {
    final all = await fetch();
    final q = query.toLowerCase().trim();
    if (q.isEmpty) return all;
    return all.where((m) => m.title.toLowerCase().contains(q)).toList();
  }
}
