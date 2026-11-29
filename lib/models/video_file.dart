/// A single playable/downloadable video file within an archive item.
///
/// For TV collections an item bundles many files named like
/// "Show S01E02 (Title).mp4"; we parse the SxxExx pattern so the UI can
/// present real seasons and episodes.
class VideoFile {
  final String name;
  final String url; // playback URL (proxied on web)
  final String downloadUrl; // direct archive.org link for downloads
  final String format;
  final int? sizeBytes;
  final double score; // used only to pick the best variant of the same content
  final int? height; // vertical resolution in px, when archive reports it
  final int? season;
  final int? episode;
  final String label;

  const VideoFile({
    required this.name,
    required this.url,
    required this.downloadUrl,
    required this.format,
    required this.label,
    this.sizeBytes,
    this.score = 0,
    this.height,
    this.season,
    this.episode,
  });

  factory VideoFile.create({
    required String name,
    required String url,
    required String downloadUrl,
    required String format,
    int? sizeBytes,
    int? height,
    double score = 0,
  }) {
    final match =
        RegExp(r'[sS](\d{1,2})[\s._-]*[eE](\d{1,3})').firstMatch(name);
    int? season;
    int? episode;
    if (match != null) {
      season = int.tryParse(match.group(1)!);
      episode = int.tryParse(match.group(2)!);
    }
    return VideoFile(
      name: name,
      url: url,
      downloadUrl: downloadUrl,
      format: format,
      sizeBytes: sizeBytes,
      height: height,
      score: score,
      season: season,
      episode: episode,
      label: _buildLabel(name, episode),
    );
  }

  bool get isEpisode => season != null && episode != null;

  /// Honest resolution badge based on the best available source.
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
    double size = b.toDouble();
    int u = 0;
    while (size >= 1024 && u < units.length - 1) {
      size /= 1024;
      u++;
    }
    return '${size.toStringAsFixed(size >= 10 || u == 0 ? 0 : 1)} ${units[u]}';
  }

  static String _buildLabel(String name, int? episode) {
    var base =
        name.replaceAll(RegExp(r'\.(mp4|m4v|webm|ogv)$', caseSensitive: false), '');
    final paren = RegExp(r'\(([^)]+)\)').firstMatch(base);
    if (episode != null) {
      if (paren != null) return paren.group(1)!.trim();
      return 'Episode $episode';
    }
    base = base.replaceAll(RegExp(r'[_\.]+'), ' ').trim();
    return base.isEmpty ? 'Play' : base;
  }
}
