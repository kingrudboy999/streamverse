import 'download_task.dart';
// Web gets the no-op stub; mobile/desktop (dart:io) gets the real impl.
import 'manager_stub.dart' if (dart.library.io) 'manager_io.dart' as impl;

/// Facade over the platform download implementation. Shared UI code uses only
/// this (never imports dart:io or flutter_downloader), so the web build is safe.
class DownloadManager {
  DownloadManager._();
  static final DownloadManager instance = DownloadManager._();

  bool get isSupported => impl.supported;
  Future<void> init() => impl.init();
  Future<bool> enqueue(String url, String fileName) => impl.enqueue(url, fileName);
  Future<List<DownloadTask>> tasks() => impl.tasks();
  Future<void> pause(String id) => impl.pause(id);
  Future<String?> resume(String id) => impl.resume(id);
  Future<void> cancel(String id) => impl.cancel(id);
  Future<void> remove(String id) => impl.remove(id);
  Future<void> open(String id) => impl.open(id);
}
