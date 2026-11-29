import 'download_task.dart';

/// Web/no-op implementation. On the web, downloads happen via the browser
/// (the Download buttons launch the file URL), so there's no managed queue.
const bool supported = false;

Future<void> init() async {}
Future<bool> enqueue(String url, String fileName) async => false;
Future<List<DownloadTask>> tasks() async => const [];
Future<void> pause(String id) async {}
Future<String?> resume(String id) async => null;
Future<void> cancel(String id) async {}
Future<void> remove(String id) async {}
Future<void> open(String id) async {}
