import 'dart:collection';
import 'video_file.dart';

/// Full details for a single title, including every playable file.
class TitleDetail {
  final String identifier;
  final String title;
  final String? description;
  final String? year;
  final String? creator;
  final List<VideoFile> videos;

  const TitleDetail({
    required this.identifier,
    required this.title,
    required this.videos,
    this.description,
    this.year,
    this.creator,
  });

  String get backdropUrl => 'https://archive.org/services/img/$identifier';

  bool get hasVideos => videos.isNotEmpty;

  /// Treated as a series when multiple files carry SxxExx episode markers.
  bool get isSeries =>
      videos.length > 1 && videos.where((v) => v.isEpisode).length > 1;

  /// Episodes grouped by season number, seasons in ascending order.
  Map<int, List<VideoFile>> get seasons {
    final map = SplayTreeMap<int, List<VideoFile>>();
    for (final v in videos) {
      final s = v.season ?? 1;
      map.putIfAbsent(s, () => []).add(v);
    }
    for (final list in map.values) {
      list.sort((a, b) => (a.episode ?? 0).compareTo(b.episode ?? 0));
    }
    return map;
  }
}
