import 'dart:async';
import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../personalization.dart';
import '../theme.dart';

/// Full-screen video player (Chewie): fullscreen, playback-speed, scrubbing,
/// buffering, plus Continue-Watching progress (saves position + auto-resumes).
class PlayerScreen extends StatefulWidget {
  final String url;
  final String title;
  final String? downloadLink;
  final bool track;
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
  late final VideoPlayerController _vp;
  ChewieController? _chewie;
  final _personal = PersonalizationService();
  bool _ready = false;
  String? _error;
  Timer? _saveTimer;

  bool get _tracking => widget.track && _personal.isSignedIn;

  @override
  void initState() {
    super.initState();
    _vp = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _init();
  }

  Future<void> _init() async {
    try {
      await _vp.initialize();
      int resume = 0;
      if (_tracking) {
        final r = await _personal.progressSeconds(widget.url);
        if (r != null && r > 0) resume = r;
      }
      if (!mounted) return;
      _chewie = ChewieController(
        videoPlayerController: _vp,
        autoPlay: true,
        looping: false,
        allowFullScreen: true,
        allowPlaybackSpeedChanging: true,
        startAt: Duration(seconds: resume),
        aspectRatio: _vp.value.aspectRatio == 0 ? 16 / 9 : _vp.value.aspectRatio,
        materialProgressColors: ChewieProgressColors(
          playedColor: kAccent,
          handleColor: kAccent,
          bufferedColor: Colors.white30,
          backgroundColor: Colors.white24,
        ),
        placeholder: Container(color: Colors.black),
        errorBuilder: (context, msg) => _errorView(),
      );
      setState(() => _ready = true);
      if (_tracking) {
        _saveTimer = Timer.periodic(const Duration(seconds: 10), (_) => _saveProgress());
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'This file could not be played in the browser.');
    }
  }

  void _saveProgress() {
    if (!_tracking || !_vp.value.isInitialized) return;
    _personal.saveProgress(
      refId: widget.url,
      kind: widget.trackKind,
      title: widget.title,
      posterUrl: widget.trackPoster,
      playUrl: widget.url,
      downloadUrl: widget.downloadLink,
      position: _vp.value.position.inSeconds,
      duration: _vp.value.duration.inSeconds,
    );
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    if (_tracking && _vp.value.isInitialized) _saveProgress();
    _chewie?.dispose();
    _vp.dispose();
    super.dispose();
  }

  Future<void> _download() async {
    await launchUrl(Uri.parse(widget.downloadLink ?? widget.url),
        webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication);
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
      body: Center(
        child: _error != null
            ? _errorView()
            : (_ready && _chewie != null)
                ? Chewie(controller: _chewie!)
                : const CircularProgressIndicator(),
      ),
    );
  }

  Widget _errorView() => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: kMuted, size: 48),
            const SizedBox(height: 12),
            const Text('This file could not be played in the browser.',
                textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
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
