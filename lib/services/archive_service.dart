import 'dart:convert';
import 'package:http/http.dart' as http;

import '../media.dart';
import '../models/title_item.dart';
import '../models/title_detail.dart';
import '../models/video_file.dart';

/// Thin client for the Internet Archive public APIs.
///
/// Everything served here is public-domain or openly licensed content, so it
/// can be legally streamed and downloaded. No API key is required.
class ArchiveService {
  static const String base = 'https://archive.org';

  /// Full-text / query search returning catalogue entries.
  Future<List<TitleItem>> search(
    String query, {
    int rows = 24,
    int page = 1,
    String sort = 'downloads desc',
  }) async {
    final buffer = StringBuffer()
      ..write('q=${Uri.encodeQueryComponent(query)}');
    for (final field in ['identifier', 'title', 'year', 'description']) {
      buffer.write('&fl[]=$field');
    }
    buffer
      ..write('&sort[]=${Uri.encodeQueryComponent(sort)}')
      ..write('&rows=$rows&page=$page&output=json');

    final uri = Uri.parse('$base/advancedsearch.php?$buffer');
    final res = await http.get(uri);
    if (res.statusCode != 200) {
      throw Exception('Search failed (${res.statusCode})');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final docs = (data['response']?['docs'] as List?) ?? const [];
    return docs
        .map((d) => TitleItem.fromJson(d as Map<String, dynamic>))
        .toList();
  }

  /// Loads item metadata and extracts the playable video files.
  Future<TitleDetail> getDetail(String identifier) async {
    final uri = Uri.parse('$base/metadata/$identifier');
    final res = await http.get(uri);
    if (res.statusCode != 200) {
      throw Exception('Failed to load title (${res.statusCode})');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final meta = (data['metadata'] as Map<String, dynamic>?) ?? const {};
    final files = (data['files'] as List?) ?? const [];

    return TitleDetail(
      identifier: identifier,
      title: _firstString(meta['title']) ?? identifier,
      description: _cleanHtml(_firstString(meta['description'])),
      year: _firstString(meta['year']) ?? _firstString(meta['date']),
      creator: _firstString(meta['creator']),
      videos: _extractVideos(identifier, files),
    );
  }

  /// Picks the best-quality variant of each distinct video.
  List<VideoFile> _extractVideos(String id, List<dynamic> files) {
    final Map<String, VideoFile> best = {};

    for (final raw in files) {
      final file = raw as Map<String, dynamic>;
      final name = file['name']?.toString() ?? '';
      final lower = name.toLowerCase();

      double extScore;
      if (lower.endsWith('.mp4') || lower.endsWith('.m4v')) {
        extScore = 3;
      } else if (lower.endsWith('.webm')) {
        extScore = 2;
      } else if (lower.endsWith('.ogv')) {
        extScore = 1;
      } else {
        continue; // not a browser-playable format
      }

      // Normalise so variants of the same content collapse to one key.
      var key = name
          .replaceAll(RegExp(r'\.(mp4|m4v|webm|ogv)$', caseSensitive: false), '')
          .replaceAll(RegExp(r'\.ia$', caseSensitive: false), '')
          .replaceAll(RegExp(r'_(512|256|64)kb$', caseSensitive: false), '')
          .toLowerCase();

      final height = int.tryParse(file['height']?.toString() ?? '');
      double score = extScore;
      if (height != null) score += height / 1000; // strongly prefer higher resolution
      if (!lower.contains('.ia.')) score += 0.2; // prefer the plain encode
      if (!lower.contains('kb.')) score += 0.1; // prefer full-bitrate

      final size = int.tryParse(file['size']?.toString() ?? '');
      final candidate = VideoFile.create(
        name: name,
        url: streamUrl(id, name),
        downloadUrl: downloadUrl(id, name),
        format: file['format']?.toString() ?? '',
        sizeBytes: size,
        height: height,
        score: score,
      );

      final existing = best[key];
      if (existing == null || candidate.score > existing.score) {
        best[key] = candidate;
      }
    }

    final list = best.values.toList()
      ..sort((a, b) {
        final sa = a.season ?? 1 << 20;
        final sb = b.season ?? 1 << 20;
        if (sa != sb) return sa.compareTo(sb);
        final ea = a.episode ?? 1 << 20;
        final eb = b.episode ?? 1 << 20;
        if (ea != eb) return ea.compareTo(eb);
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return list;
  }
}

String? _firstString(dynamic value) {
  if (value == null) return null;
  if (value is String) return value.trim().isEmpty ? null : value.trim();
  if (value is List && value.isNotEmpty) return value.first.toString().trim();
  return value.toString();
}

String? _cleanHtml(String? input) {
  if (input == null) return null;
  final text = input
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return text.isEmpty ? null : text;
}
