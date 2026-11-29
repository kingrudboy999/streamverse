import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../personalization.dart';
import '../theme.dart';

/// Full-screen video player with scrubbing, play/pause, download, and
/// Continue-Watching progress (saves position + auto-resumes when signed in).
class PlayerScreen extends StatefulWidget {
  final String url;
  final String title;
  final String? downloadLink;
  final bool track; // save/restore progress for Continue Watching
  final String? trackKind;
  final String? trackPoster;

  const PlayerScreen({
    super.key,
    required this.url,
    required this.title,
    this.downloadLink,
    this.track = false,
    this.trackKind,
    this.trackPoster,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late final VideoPlayerController _controller;
  final _personal = PersonalizationService();
  bool _ready = false;
  bool _controlsVisible = true;
  String? _error;
  Timer? _saveTimer;

  bool get _tracking => widget.track && _personal.isSignedIn;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..initialize().then((_) async {
        if (!mounted) return;
        if (_tracking) {
          final resume = await _personal.progressSeconds(widget.url);
          if (resume != null && resume > 0) {
            await _controller.seekTo(Duration(seconds: resume));
          }
        }
        if (!mounted) return;
        setState(() => _ready = true);
        _controller.play();
        if (_tracking) {
          _saveTimer = Timer.periodic(const Duration(seconds: 10), (_) => _saveProgress());
        }
      }).catchError((Object e) {
        if (!mounted) return;
        setState(() => _error = 'This file could not be played in the browser.');
      });
    _controller.addListener(_tick);
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  void _saveProgress() {
    if (!_tracking || !_controller.value.isInitialized) return;
    _personal.saveProgress(
      refId: widget.url,
      kind: widget.trackKind,
      title: widget.title,
      posterUrl: widget.trackPoster,
      playUrl: widget.url,
      downloadUrl: widget.downloadLink,
      position: _controller.value.position.inSeconds,
      duration: _controller.value.duration.inSeconds,
    );
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    if (_tracking && _controller.value.isInitialized) _saveProgress();
    _controller.removeListener(_tick);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _download() async {
    final uri = Uri.parse(widget.downloadLink ?? widget.url);
    await launchUrl(uri, webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Download',
            onPressed: _download,
            icon: const Icon(Icons.download_rounded),
          ),
        ],
      ),
      body: Center(child: _body()),
    );
  }

  Widget _body() {
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: kMuted, size: 48),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: kMuted)),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _download,
              icon: const Icon(Icons.download_rounded),
              label: const Text('Download instead'),
            ),
          ],
        ),
      );
    }

    if (!_ready) {
      return const CircularProgressIndicator();
    }

    return GestureDetector(
      onTap: () => setState(() => _controlsVisible = !_controlsVisible),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AspectRatio(
            aspectRatio: _controller.value.aspectRatio == 0
                ? 16 / 9
                : _controller.value.aspectRatio,
            child: VideoPlayer(_controller),
          ),
          if (_controlsVisible) _controls(),
        ],
      ),
    );
  }

  Widget _controls() {
    final value = _controller.value;
    final position = value.position;
    final duration = value.duration;
    return Positioned.fill(
      child: Container(
        color: Colors.black26,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Spacer(),
            IconButton(
              iconSize: 64,
              color: Colors.white,
              icon: Icon(value.isPlaying
                  ? Icons.pause_circle_filled
                  : Icons.play_circle_fill),
              onPressed: () => setState(
                () => value.isPlaying ? _controller.pause() : _controller.play(),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Text(_fmt(position), style: const TextStyle(color: Colors.white, fontSize: 12)),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: VideoProgressIndicator(
                        _controller,
                        allowScrubbing: true,
                        colors: const VideoProgressColors(
                          playedColor: kAccent,
                          bufferedColor: Colors.white30,
                          backgroundColor: Colors.white12,
                        ),
                      ),
                    ),
                  ),
                  Text(_fmt(duration), style: const TextStyle(color: Colors.white, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    final m = two(d.inMinutes.remainder(60));
    final s = two(d.inSeconds.remainder(60));
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }
}
