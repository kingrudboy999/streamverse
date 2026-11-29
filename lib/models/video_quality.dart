/// A selectable playback quality variant for a title.
class VideoQuality {
  final String label; // e.g. "720p", "480p", "Data saver"
  final String url; // stream URL for this variant
  const VideoQuality({required this.label, required this.url});
}
