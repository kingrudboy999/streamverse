/// Platform-agnostic view of a download (shared by web stub + Android impl).
class DownloadTask {
  final String id;
  final String name;
  final String url;
  final String status; // enqueued|running|paused|complete|failed|canceled|undefined
  final int progress; // 0..100
  final String? savedDir;

  const DownloadTask({
    required this.id,
    required this.name,
    required this.url,
    required this.status,
    required this.progress,
    this.savedDir,
  });

  bool get isComplete => status == 'complete';
  bool get isRunning => status == 'running' || status == 'enqueued';
  bool get isPaused => status == 'paused';
  bool get isFailed => status == 'failed' || status == 'canceled';
}
