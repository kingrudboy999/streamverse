import 'download_task.dart';

/// Download manager facade.
///
/// In-app managed downloads (queue/pause/resume) are currently disabled because
/// the native background-download plugin requires on-device validation. Until
/// that's verified, downloads happen through the device browser / system
/// downloader (see startDownload), which works on both web and Android.
class DownloadManager {
  DownloadManager._();
  static final DownloadManager instance = DownloadManager._();

  bool get isSupported => false;
  Future<void> init() async {}
  Future<bool> enqueue(String url, String fileName) async => false;
  Future<List<DownloadTask>> tasks() async => const [];
  Future<void> pause(String id) async {}
  Future<String?> resume(String id) async => null;
  Future<void> cancel(String id) async {}
  Future<void> remove(String id) async {}
  Future<void> open(String id) async {}
}
