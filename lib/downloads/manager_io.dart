import 'dart:io';
import 'package:flutter_downloader/flutter_downloader.dart' as fd;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import 'download_task.dart';

/// Android/desktop implementation backed by flutter_downloader.
/// NOTE: this path only runs in the APK build and cannot be exercised on the
/// web preview — validate on a real Android device.
const bool supported = true;

Future<void> init() async {
  await fd.FlutterDownloader.initialize(debug: false, ignoreSsl: true);
}

Future<String> _dir() async {
  Directory? d = await getExternalStorageDirectory();
  d ??= await getApplicationDocumentsDirectory();
  final dir = Directory('${d.path}/StreamVerse');
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir.path;
}

Future<void> _perm() async {
  if (Platform.isAndroid) {
    await Permission.storage.request();
  }
}

String _sanitize(String n) {
  final s = n.replaceAll(RegExp(r'[^\w\s.\-()]'), '_').trim();
  return s.isEmpty ? 'video_${DateTime.now().millisecondsSinceEpoch}.mp4' : s;
}

Future<bool> enqueue(String url, String fileName) async {
  await _perm();
  final dir = await _dir();
  final id = await fd.FlutterDownloader.enqueue(
    url: url,
    savedDir: dir,
    fileName: _sanitize(fileName),
    showNotification: true,
    openFileFromNotification: true,
  );
  return id != null;
}

String _statusName(fd.DownloadTaskStatus s) {
  if (s == fd.DownloadTaskStatus.complete) return 'complete';
  if (s == fd.DownloadTaskStatus.running) return 'running';
  if (s == fd.DownloadTaskStatus.paused) return 'paused';
  if (s == fd.DownloadTaskStatus.failed) return 'failed';
  if (s == fd.DownloadTaskStatus.canceled) return 'canceled';
  if (s == fd.DownloadTaskStatus.enqueued) return 'enqueued';
  return 'undefined';
}

Future<List<DownloadTask>> tasks() async {
  final list = await fd.FlutterDownloader.loadTasks() ?? [];
  return list
      .map((t) => DownloadTask(
            id: t.taskId,
            name: t.filename ?? 'file',
            url: t.url,
            status: _statusName(t.status),
            progress: t.progress,
            savedDir: t.savedDir,
          ))
      .toList()
      .reversed
      .toList();
}

Future<void> pause(String id) => fd.FlutterDownloader.pause(taskId: id);
Future<String?> resume(String id) => fd.FlutterDownloader.resume(taskId: id);
Future<void> cancel(String id) => fd.FlutterDownloader.cancel(taskId: id);
Future<void> remove(String id) =>
    fd.FlutterDownloader.remove(taskId: id, shouldDeleteContent: true);
Future<void> open(String id) async {
  await fd.FlutterDownloader.open(taskId: id);
}
