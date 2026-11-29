import 'dart:convert';
import 'package:http/http.dart' as http;

/// Wikimedia Commons integration — freely-licensed, actually-downloadable video
/// (CC0 / CC BY / CC BY-SA / Public Domain). Every item carries its licence and
/// attribution, as the licences require.
class WikimediaService {
  static const String _endpoint = 'https://commons.wikimedia.org/w/api.php';
  static final Map<String, List<WikiVideo>> _cache = {};

  Future<List<WikiVideo>> search(String query, {int limit = 20, int offset = 0}) async {
    final key = '$query|$limit|$offset';
    if (_cache.containsKey(key)) return _cache[key]!;

    final search = Uri.encodeQueryComponent('filetype:video $query');
    final url =
        '$_endpoint?action=query&generator=search&gsrsearch=$search&gsrnamespace=6'
        '&gsrlimit=$limit&gsroffset=$offset'
        '&prop=imageinfo&iiprop=url|size|mime|dimensions|extmetadata&iiurlwidth=400'
        '&format=json&origin=*';

    final res = await http.get(Uri.parse(url));
    if (res.statusCode != 200) {
      throw Exception('Wikimedia search failed (${res.statusCode})');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final pages = (data['query']?['pages'] as Map<String, dynamic>?) ?? const {};

    final seen = <String>{};
    final out = <WikiVideo>[];
    for (final entry in pages.values) {
      final page = entry as Map<String, dynamic>;
      final infoList = page['imageinfo'] as List?;
      if (infoList == null || infoList.isEmpty) continue;
      final ii = infoList.first as Map<String, dynamic>;
      final mime = ii['mime']?.toString() ?? '';
      if (!mime.startsWith('video') && mime != 'application/ogg') continue;
      final fileUrl = ii['url']?.toString();
      if (fileUrl == null || !seen.add(fileUrl)) continue;
      out.add(WikiVideo.fromPage(page, ii));
    }
    // search results come back unordered (keyed by pageid); keep index order
    out.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    _cache[key] = out;
    return out;
  }
}

String? _strip(String? html) {
  if (html == null) return null;
  final t = html
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return t.isEmpty ? null : t;
}

class WikiVideo {
  final String title;
  final String url;
  final String mime;
  final String? thumbUrl;
  final int? sizeBytes;
  final int? width;
  final int? height;
  final String? license;
  final String? author;
  final String? description;
  final String filePageUrl;

  const WikiVideo({
    required this.title,
    required this.url,
    required this.mime,
    this.thumbUrl,
    this.sizeBytes,
    this.width,
    this.height,
    this.license,
    this.author,
    this.description,
    required this.filePageUrl,
  });

  factory WikiVideo.fromPage(Map<String, dynamic> page, Map<String, dynamic> ii) {
    final ext = (ii['extmetadata'] as Map<String, dynamic>?) ?? const {};
    String? meta(String k) => (ext[k] as Map<String, dynamic>?)?['value']?.toString();
    final rawTitle = (page['title'] ?? '').toString().replaceFirst('File:', '');
    return WikiVideo(
      title: rawTitle.replaceAll(RegExp(r'\.(webm|ogv|ogg|mp4|mov)$', caseSensitive: false), ''),
      url: ii['url'].toString(),
      mime: ii['mime']?.toString() ?? '',
      thumbUrl: ii['thumburl']?.toString(),
      sizeBytes: ii['size'] is int ? ii['size'] as int : int.tryParse(ii['size']?.toString() ?? ''),
      width: ii['width'] as int?,
      height: ii['height'] as int?,
      license: meta('LicenseShortName'),
      author: _strip(meta('Artist')),
      description: _strip(meta('ImageDescription')),
      filePageUrl: ii['descriptionurl']?.toString() ??
          'https://commons.wikimedia.org/wiki/${Uri.encodeComponent((page['title'] ?? '').toString())}',
    );
  }

  /// webm/ogg(theora)/mp4 play in Chromium-based browsers; others: download only.
  bool get browserPlayable =>
      mime == 'video/webm' || mime == 'video/mp4' || mime == 'application/ogg' || mime == 'video/ogg';

  String get qualityLabel {
    final h = height;
    if (h == null || h <= 0) return 'SD';
    if (h >= 2160) return '4K';
    if (h >= 1080) return '1080p';
    if (h >= 720) return '720p';
    if (h >= 480) return '480p';
    return 'SD';
  }

  String get sizeLabel {
    final b = sizeBytes;
    if (b == null || b <= 0) return '';
    const units = ['B', 'KB', 'MB', 'GB'];
    double s = b.toDouble();
    int u = 0;
    while (s >= 1024 && u < units.length - 1) { s /= 1024; u++; }
    return '${s.toStringAsFixed(s >= 10 || u == 0 ? 0 : 1)} ${units[u]}';
  }
}
