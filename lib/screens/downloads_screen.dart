import 'dart:async';
import 'package:flutter/material.dart';

import '../downloads/download_manager.dart';
import '../downloads/download_task.dart';
import '../theme.dart';

/// Download manager + offline library. On Android it shows the live queue
/// (progress, pause/resume/cancel) and completed/offline items. On web it
/// explains that managed downloads live in the Android app.
class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  final _dm = DownloadManager.instance;
  List<DownloadTask> _tasks = const [];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (_dm.isSupported) {
      _refresh();
      _timer = Timer.periodic(const Duration(milliseconds: 1500), (_) => _refresh());
    }
  }

  Future<void> _refresh() async {
    final t = await _dm.tasks();
    if (mounted) setState(() => _tasks = t);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: kBackground, title: const Text('Downloads & Offline')),
      body: !_dm.isSupported ? _webMessage() : _list(),
    );
  }

  Widget _webMessage() => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.download_for_offline, color: kMuted, size: 48),
              SizedBox(height: 14),
              Text('Tap Download on any playable title — files save through your '
                  'device\'s browser / downloader.',
                  textAlign: TextAlign.center, style: TextStyle(color: kMuted, fontSize: 14)),
              SizedBox(height: 8),
              Text('A built-in queue with pause/resume is planned for the Android '
                  'app after on-device testing.',
                  textAlign: TextAlign.center, style: TextStyle(color: kMuted, fontSize: 12.5)),
            ],
          ),
        ),
      );

  Widget _list() {
    if (_tasks.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('No downloads yet. Tap Download on any playable title.',
              textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _tasks.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _tile(_tasks[i]),
    );
  }

  Widget _tile(DownloadTask t) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(t.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            ),
            Text(t.isComplete ? 'Done' : '${t.progress}%',
                style: TextStyle(color: t.isComplete ? kAccent : kMuted, fontSize: 12)),
          ]),
          const SizedBox(height: 8),
          if (!t.isComplete)
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: t.progress > 0 ? t.progress / 100 : null,
                minHeight: 4,
                backgroundColor: kSurfaceAlt,
                valueColor: AlwaysStoppedAnimation(t.isFailed ? Colors.orange : kAccent),
              ),
            ),
          const SizedBox(height: 8),
          Row(children: [
            Text(t.status, style: const TextStyle(color: kMuted, fontSize: 11)),
            const Spacer(),
            if (t.isComplete)
              _btn(Icons.play_arrow, 'Play', () => _dm.open(t.id)),
            if (t.isRunning) _btn(Icons.pause, 'Pause', () => _act(_dm.pause(t.id))),
            if (t.isPaused) _btn(Icons.play_arrow, 'Resume', () => _act(_dm.resume(t.id))),
            if (t.isFailed) _btn(Icons.refresh, 'Retry', () => _act(_dm.resume(t.id))),
            _btn(Icons.delete_outline, 'Remove', () => _act(_dm.remove(t.id))),
          ]),
        ],
      ),
    );
  }

  Future<void> _act(Future<dynamic> f) async {
    await f;
    await _refresh();
  }

  Widget _btn(IconData icon, String label, VoidCallback onTap) => TextButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 16),
        label: Text(label, style: const TextStyle(fontSize: 12)),
        style: TextButton.styleFrom(foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 8)),
      );
}
