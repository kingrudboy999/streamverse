import 'dart:convert';
import 'package:http/http.dart' as http;

/// Wikidata enrichment — reliable facts (director, country, release date) looked
/// up by IMDb ID (P345). Free, CORS-enabled. Best-effort: returns null on miss.
class WikidataService {
  static final Map<String, WikiFacts?> _cache = {};

  Future<WikiFacts?> factsByImdb(String imdbId) async {
    if (!imdbId.startsWith('tt')) return null;
    if (_cache.containsKey(imdbId)) return _cache[imdbId];
    final query = '''
SELECT ?directorLabel ?countryLabel ?date WHERE {
  ?film wdt:P345 "$imdbId".
  OPTIONAL { ?film wdt:P57 ?director. }
  OPTIONAL { ?film wdt:P495 ?country. }
  OPTIONAL { ?film wdt:P577 ?date. }
  SERVICE wikibase:label { bd:serviceParam wikibase:language "en". }
} LIMIT 25''';
    final url = 'https://query.wikidata.org/sparql?format=json&query=${Uri.encodeQueryComponent(query)}';
    try {
      final res = await http.get(Uri.parse(url), headers: {'Accept': 'application/sparql-results+json'});
      if (res.statusCode != 200) return _cache[imdbId] = null;
      final data = json.decode(res.body) as Map<String, dynamic>;
      final rows = (data['results']?['bindings'] as List?) ?? const [];
      if (rows.isEmpty) return _cache[imdbId] = null;
      final directors = <String>{};
      final countries = <String>{};
      String? date;
      for (final r in rows) {
        final m = r as Map<String, dynamic>;
        final d = m['directorLabel']?['value']?.toString();
        final c = m['countryLabel']?['value']?.toString();
        final dt = m['date']?['value']?.toString();
        if (d != null && !d.startsWith('Q')) directors.add(d);
        if (c != null && !c.startsWith('Q')) countries.add(c);
        if (dt != null && date == null) date = dt.length >= 10 ? dt.substring(0, 10) : dt;
      }
      if (directors.isEmpty && countries.isEmpty && date == null) {
        return _cache[imdbId] = null;
      }
      return _cache[imdbId] = WikiFacts(
        directors: directors.toList(),
        countries: countries.toList(),
        releaseDate: date,
      );
    } catch (_) {
      return _cache[imdbId] = null;
    }
  }
}

class WikiFacts {
  final List<String> directors;
  final List<String> countries;
  final String? releaseDate;
  const WikiFacts({this.directors = const [], this.countries = const [], this.releaseDate});

  bool get isEmpty => directors.isEmpty && countries.isEmpty && releaseDate == null;
}
