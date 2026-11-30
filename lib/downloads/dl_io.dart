import 'dart:convert';
import 'dart:io';

import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../notifications/notif_service.dart';
import '../personalization.dart';
import 'dl_models.dart';

/// Android/desktop in-app downloader: streams the file to app storage with live
/// progress, persists an index for the offline library, and plays local files
/// in-app. Pure Dart + path_provider (no native background service), so it can't
/// crash the app at launch.
class AppDownloads extends ChangeNotifier {
  AppDownloads._();
  static final AppDownloads instance = AppDownloads._();

  final List<DlItem> _items = [];
  bool _loaded = false;
  Directory? _dir;

  bool get supported => true;
  List<DlItem> get items => List.unmodifiable(_items);

  Future<Directory> _directory() async {
    _dir ??= Directory('${(await getApplicationDocumentsDirectory()).path}/downloads');
    if (!await _dir!.exists()) await _dir!.create(recursive: true);
    return _dir!;
  }

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final idx = File('${(await _directory()).path}/index.json');
      if (await idx.exists()) {
        final list = jsonDecode(await idx.readAsString()) as List;
        _items.addAll(list.map((e) => DlItem.fromJson(e as Map<String, dynamic>)));
        for (final it in _items) {
          if (it.isDownloading) it.status = 'failed'; // interrupted by a previous exit
        }
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _persist() async {
    try {
      final f = File('${(await _directory()).path}/index.json');
      await f.writeAsString(jsonEncode(_items.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }

  String _id(String url) => url.hashCode.toUnsigned(32).toString();

  String _fileName(String title, String url) {
    final ext = url.contains('.webm')
        ? 'webm'
        : url.contains('.ogv')
            ? 'ogv'
            : url.contains('.mkv')
                ? 'mkv'
                : 'mp4';
    final safe = title.replaceAll(RegExp(r'[^\w\s.-]'), '_').trim();
    return '${safe.isEmpty ? 'video' : safe}_${_id(url)}.$ext';
  }

  Future<void> start({required String url, required String title, String? poster}) async {
    await load();
    final id = _id(url);
    if (_items.any((e) => e.id == id && e.isDone)) return;
    _items.removeWhere((e) => e.id == id);
    final item = DlItem(id: id, title: title, url: url, poster: poster, status: 'downloading');
    _items.insert(0, item);
    notifyListeners();

    try {
      final file = File('${(await _directory()).path}/${_fileName(title, url)}');
      final resp = await http.Client().send(http.Request('GET', Uri.parse(url)));
      if (resp.statusCode < 200 || resp.statusCode >= 400) {
        item.status = 'failed';
        notifyListeners();
        await _persist();
        return;
      }
      item.total = resp.contentLength ?? 0;
      final sink = file.openWrite();
      int count = 0;
      int lastNotify = 0;
      await for (final chunk in resp.stream) {
        sink.add(chunk);
        count += chunk.length;
        item.received = count;
        if (count - lastNotify > 400000) {
          lastNotify = count;
          notifyListeners();
        }
      }
      await sink.close();
      item.status = 'done';
      item.filePath = file.path;
      NotificationsService().create('Download complete',
          body: title, kind: 'download');
      // Native system-tray notification (phone), not just the in-app centre.
      NotificationService().showDownloadComplete(title);
    } catch (_) {
      item.status = 'failed';
    }
    notifyListeners();
    await _persist();
  }

  Future<void> delete(String id) async {
    final i = _items.indexWhere((e) => e.id == id);
    if (i < 0) return;
    final it = _items[i];
    if (it.filePath != null) {
      try {
        final f = File(it.filePath!);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    _items.removeAt(i);
    notifyListeners();
    await _persist();
  }
}

/// Plays a downloaded file from local storage, fully offline.
Future<void> playOffline(BuildContext context, DlItem item) async {
  if (item.filePath == null) return;
  await Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => _LocalPlayer(path: item.filePath!, title: item.title)),
  );
}

class _LocalPlayer extends StatefulWidget {
  final String path;
  final String title;
  const _LocalPlayer({required this.path, required this.title});

  @override
  State<_LocalPlayer> createState() => _LocalPlayerState();
}

class _LocalPlayerState extends State<_LocalPlayer> {
  late final VideoPlayerController _vp;
  ChewieController? _chewie;
  String? _error;

  @override
  void initState() {
    super.initState();
    _vp = VideoPlayerController.file(File(widget.path));
    _vp.initialize().then((_) {
      if (!mounted) return;
      setState(() {
        _chewie = ChewieController(
          videoPlayerController: _vp,
          autoPlay: true,
          allowFullScreen: true,
          allowPlaybackSpeedChanging: true,
          aspectRatio: _vp.value.aspectRatio == 0 ? 16 / 9 : _vp.value.aspectRatio,
        );
      });
    }).catchError((_) {
      if (mounted) setState(() => _error = 'Could not play this downloaded file.');
    });
  }

  @override
  void dispose() {
    _chewie?.dispose();
    _vp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: Center(
        child: _error != null
            ? Text(_error!, style: const TextStyle(color: Colors.white70))
            : _chewie != null
                ? Chewie(controller: _chewie!)
                : const CircularProgressIndicator(),
      ),
    );
  }
}
