/// A single in-app download record (shared by web stub + Android impl).
class DlItem {
  final String id;
  final String title;
  final String url;
  final String? poster;
  String status; // downloading | done | failed
  int received;
  int total;
  String? filePath;

  DlItem({
    required this.id,
    required this.title,
    required this.url,
    this.poster,
    this.status = 'downloading',
    this.received = 0,
    this.total = 0,
    this.filePath,
  });

  double get progress => total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
  bool get isDone => status == 'done';
  bool get isFailed => status == 'failed';
  bool get isDownloading => status == 'downloading';

  String get sizeLabel {
    final b = total > 0 ? total : received;
    if (b <= 0) return '';
    const u = ['B', 'KB', 'MB', 'GB'];
    double s = b.toDouble();
    int i = 0;
    while (s >= 1024 && i < u.length - 1) { s /= 1024; i++; }
    return '${s.toStringAsFixed(s >= 10 || i == 0 ? 0 : 1)} ${u[i]}';
  }

  Map<String, dynamic> toJson() => {
        'id': id, 'title': title, 'url': url, 'poster': poster,
        'status': status, 'received': received, 'total': total, 'filePath': filePath,
      };

  factory DlItem.fromJson(Map<String, dynamic> j) => DlItem(
        id: j['id'].toString(),
        title: (j['title'] ?? '').toString(),
        url: (j['url'] ?? '').toString(),
        poster: j['poster']?.toString(),
        status: (j['status'] ?? 'done').toString(),
        received: (j['received'] as num?)?.toInt() ?? 0,
        total: (j['total'] as num?)?.toInt() ?? 0,
        filePath: j['filePath']?.toString(),
      );
}
