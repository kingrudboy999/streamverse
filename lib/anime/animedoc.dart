import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config.dart';
import 'anime_models.dart';

/// Client for the AnimeDoc API, routed through our `/api/animedoc` serverless
/// proxy so the API key is never shipped to the client (web or APK).
///
/// AnimeDoc is a paid-tier streaming API; the supplied key is on the Free plan
/// (20 requests/day, no stream-proxy, no playable filter, no commercial use).
/// So this service is deliberately *best-effort*: its highest-value job is
/// turning a title the user opened into a real, authorized stream (search →
/// media-sources). When the daily quota is exhausted (HTTP 402/403/429) it
/// disables itself for the session and the UI falls back to AniList / Jikan /
/// the Internet Archive. Everything here lights up fully on a paid plan.
class AnimeDocService {
  // Shared session state so one 429 stops the whole app from hammering quota.
  static bool _quotaExhausted = false;
  static bool get available => !_quotaExhausted;

  static final Map<String, dynamic> _cache = {};

  Uri _proxy(Map<String, String> params) {
    final base = kIsWeb ? Uri.base.resolve('/api/animedoc') : Uri.parse('$kApiOrigin/api/animedoc');
    return base.replace(queryParameters: params);
  }

  Future<Map<String, dynamic>?> _get(Map<String, String> params, {bool cache = false}) async {
    if (_quotaExhausted) return null;
    final key = params.toString();
    if (cache && _cache.containsKey(key)) return _cache[key] as Map<String, dynamic>?;
    try {
      final res = await http.get(_proxy(params));
      if (res.statusCode == 402 || res.statusCode == 403 || res.statusCode == 429) {
        _quotaExhausted = true; // out of quota / feature not on this plan
        return null;
      }
      if (res.statusCode != 200) return null;
      final remaining = res.headers['x-ratelimit-remaining'];
      if (remaining != null && int.tryParse(remaining) == 0) _quotaExhausted = true;
      final data = json.decode(res.body) as Map<String, dynamic>;
      if (cache) _cache[key] = data;
      return data;
    } catch (_) {
      return null;
    }
  }

  /// Plan + usage (for the Providers screen / diagnostics).
  Future<Map<String, dynamic>?> account() => _get({'op': 'account'}, cache: true);

  /// Catalog search → unified titles (also used by the global search screen).
  Future<List<AnimeTitle>> search(String keyword, {int page = 1}) async {
    final data = await _get({'op': 'search', 'keyword': keyword, 'page': '$page'}, cache: true);
    final items = (((data ?? const {})['data'] ?? const {})['items'] as List?) ?? const [];
    return items
        .map((e) => _titleFromSearch(e as Map<String, dynamic>))
        .where((t) => t.title.isNotEmpty)
        .toList();
  }

  /// A guaranteed-playable anime episode + movie (any key) — used to show a
  /// genuinely working AnimeDoc stream without spending search quota.
  Future<List<_SampleItem>> sample() async {
    final data = await _get({'op': 'sample'}, cache: true);
    final titles = (((data ?? const {})['data'] ?? const {})['titles'] as List?) ?? const [];
    return titles
        .map((e) => _SampleItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Resolve a title to a real, playable bundle. Returns null when nothing is
  /// found or the quota is gone. [se]/[ep] default to a movie (0/0) unless the
  /// resolved title is a series, in which case episode 1 is used.
  Future<AnimePlayback?> resolvePlayback(
    String title, {
    int? year,
    int se = 0,
    int ep = 0,
  }) async {
    final results = await search(title);
    if (results.isEmpty) return null;
    final match = _bestMatch(results, title, year);
    if (match == null) return null;
    final isSeries = !match.isMovie;
    return mediaSources(
      subjectId: match.id,
      detailPath: match.detailPath ?? '',
      se: isSeries ? (se == 0 ? 1 : se) : 0,
      ep: isSeries ? (ep == 0 ? 1 : ep) : 0,
    );
  }

  /// Playable video URLs + subtitles for one episode/movie.
  Future<AnimePlayback?> mediaSources({
    required String subjectId,
    required String detailPath,
    int se = 0,
    int ep = 0,
  }) async {
    final data = await _get({
      'op': 'media-sources',
      'subjectId': subjectId,
      'detailPath': detailPath,
      'se': '$se',
      'ep': '$ep',
    });
    final d = (data ?? const {})['data'] as Map<String, dynamic>?;
    if (d == null) return null;

    final downloads = (d['downloads'] as List?) ?? const [];
    final sources = <AnimeVideoSource>[];
    for (final raw in downloads) {
      final m = raw as Map<String, dynamic>;
      final url = (m['url'] ?? '').toString();
      if (url.isEmpty || m['vipLocked'] == true) continue;
      final codec = (m['codecName'] ?? '').toString().toLowerCase();
      // Browsers can't decode HEVC/H.265 — on web, keep only H.264 variants.
      final isHevc = codec.contains('hevc') || codec.contains('265');
      if (kIsWeb && isHevc) continue;
      sources.add(AnimeVideoSource(
        provider: AnimeProvider.animedoc,
        url: _playUrl(url),
        height: (m['resolution'] as num?)?.toInt(),
        format: (m['format'] ?? 'MP4').toString(),
        codec: m['codecName'] as String?,
        sizeBytes: int.tryParse('${m['size']}'),
        downloadable: false, // third-party stream — not an authorized download
      ));
    }
    sources.sort((a, b) => (b.height ?? 0).compareTo(a.height ?? 0));

    final captions = (d['captions'] as List?) ?? const [];
    final subs = <AnimeSubtitle>[];
    for (final raw in captions) {
      final m = raw as Map<String, dynamic>;
      final url = (m['url'] ?? '').toString();
      if (url.isEmpty) continue;
      subs.add(AnimeSubtitle(
        url: _playUrl(url),
        language: (m['lanName'] ?? m['lan'] ?? 'Subtitle').toString(),
        code: (m['lan'] ?? '').toString(),
      ));
    }
    if (sources.isEmpty) return null;
    return AnimePlayback(sources: sources, subtitles: subs);
  }

  /// Play the signed CDN URL directly. The CDN already sends
  /// `Access-Control-Allow-Origin: *`, and it rate-limits datacenter IPs, so
  /// proxying through our server is counterproductive — the browser (on a normal
  /// connection) plays it directly. On web we additionally keep only H.264
  /// (browsers can't decode HEVC); native plays any codec via ExoPlayer.
  String _playUrl(String url) {
    return url;
  }

  AnimeTitle? _bestMatch(List<AnimeTitle> results, String title, int? year) {
    final want = _norm(title);
    final playable = results.where((r) => r.maybePlayable).toList();
    final pool = playable.isNotEmpty ? playable : results;
    AnimeTitle? exact;
    for (final r in pool) {
      if (_norm(r.title) == want) {
        if (year == null || r.year == null || r.year == year) return r;
        exact ??= r;
      }
    }
    if (exact != null) return exact;
    // Fall back to the first playable result that shares the leading words.
    for (final r in pool) {
      if (_norm(r.title).startsWith(want) || want.startsWith(_norm(r.title))) return r;
    }
    return pool.isNotEmpty ? pool.first : null;
  }

  String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'\[[^\]]*\]'), '')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();

  AnimeTitle _titleFromSearch(Map<String, dynamic> j) {
    final cover = j['cover'] as Map<String, dynamic>?;
    final genres = (j['genre'] ?? '')
        .toString()
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && e.toLowerCase() != 'anime')
        .toList();
    int? year;
    final rd = (j['releaseDate'] ?? '').toString();
    if (rd.length >= 4) year = int.tryParse(rd.substring(0, 4));
    final isMovie = j['subjectType'] == 1;
    return AnimeTitle(
      provider: AnimeProvider.animedoc,
      id: (j['subjectId'] ?? '').toString(),
      detailPath: j['detailPath'] as String?,
      title: (j['title'] ?? '').toString(),
      synopsis: (j['description'] ?? '').toString().isEmpty ? null : j['description'] as String?,
      posterUrl: cover?['url'] as String?,
      score: double.tryParse('${j['imdbRatingValue']}'),
      year: year,
      genres: genres,
      format: isMovie ? 'MOVIE' : 'TV',
      maybePlayable: j['hasResource'] == true,
    );
  }
}

class _SampleItem {
  final String kind; // anime / movie
  final String title;
  final String subjectId;
  final String detailPath;
  final int se;
  final int ep;
  const _SampleItem({
    required this.kind,
    required this.title,
    required this.subjectId,
    required this.detailPath,
    required this.se,
    required this.ep,
  });
  factory _SampleItem.fromJson(Map<String, dynamic> j) => _SampleItem(
        kind: (j['kind'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        subjectId: (j['subjectId'] ?? '').toString(),
        detailPath: (j['detailPath'] ?? '').toString(),
        se: (j['se'] as num?)?.toInt() ?? 0,
        ep: (j['ep'] as num?)?.toInt() ?? 0,
      );
}

/// Public view of a sample item for the hub.
class AnimeDocSample {
  final String kind;
  final String title;
  final String subjectId;
  final String detailPath;
  final int se;
  final int ep;
  const AnimeDocSample(this.kind, this.title, this.subjectId, this.detailPath, this.se, this.ep);
}

extension AnimeDocSamples on AnimeDocService {
  Future<List<AnimeDocSample>> samples() async {
    final s = await sample();
    return s
        .map((e) => AnimeDocSample(e.kind, e.title, e.subjectId, e.detailPath, e.se, e.ep))
        .toList();
  }
}
