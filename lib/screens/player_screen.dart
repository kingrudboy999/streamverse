import 'dart:async';
import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../models/video_quality.dart';
import '../personalization.dart';
import '../pip_android.dart';
import '../player/pip.dart';
import '../theme.dart';

/// Full-screen video player (Chewie): fullscreen, playback-speed, scrubbing,
/// buffering, subtitles (when available), quality switching, and
/// Continue-Watching progress (saves position + auto-resumes).
class PlayerScreen extends StatefulWidget {
  final String url;
  final String title;
  final String? downloadLink;
  final bool track;
  final String? trackKind;
  final String? trackPoster;

  /// Optional alternate qualities (highest first). When provided, a quality
  /// menu appears and [url] should match one of these.
  final List<VideoQuality> qualities;

  /// Optional subtitle file URL (.vtt or .srt) shown as captions.
  final String? subtitleUrl;

  const PlayerScreen({
    super.key,
    required this.url,
    required this.title,
    this.downloadLink,
    this.track = false,
    this.trackKind,
    this.trackPoster,
    this.qualities = const [],
    this.subtitleUrl,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  VideoPlayerController? _vp;
  ChewieController? _chewie;
  final _personal = PersonalizationService();
  bool _ready = false;
  String? _error;
  Timer? _saveTimer;

  late String _currentUrl;
  Subtitles? _subtitles;

  bool get _tracking => widget.track && _personal.isSignedIn;

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.url;
    AndroidPip.setAllowed(true); // enable auto-PiP on home-swipe
    _loadSubtitles();
    _init(resumeFromSaved: true);
  }

  Future<void> _loadSubtitles() async {
    final sub = widget.subtitleUrl;
    if (sub == null || sub.isEmpty) return;
    try {
      final res = await http.get(Uri.parse(sub));
      if (res.statusCode != 200) return;
      final body = res.body;
      final ClosedCaptionFile file = sub.toLowerCase().contains('.srt')
          ? SubRipCaptionFile(body)
          : WebVTTCaptionFile(body);
      final subs = file.captions
          .map((c) => Subtitle(index: c.number, start: c.start, end: c.end, text: c.text))
          .toList();
      if (!mounted || subs.isEmpty) return;
      setState(() => _subtitles = Subtitles(subs));
      // Rebuild Chewie so captions attach.
      if (_vp != null && _vp!.value.isInitialized) {
        _attachChewie(startAt: _vp!.value.position);
      }
    } catch (_) {}
  }

  Future<void> _init({bool resumeFromSaved = false, Duration startAt = Duration.zero}) async {
    try {
      final vp = VideoPlayerController.networkUrl(Uri.parse(_currentUrl));
      await vp.initialize();
      Duration begin = startAt;
      if (resumeFromSaved && _tracking) {
        final r = await _personal.progressSeconds(widget.url);
        if (r != null && r > 0) begin = Duration(seconds: r);
      }
      if (!mounted) {
        await vp.dispose();
        return;
      }
      _vp = vp;
      _attachChewie(startAt: begin);
      setState(() => _ready = true);
      _saveTimer ??= _tracking
          ? Timer.periodic(const Duration(seconds: 10), (_) => _saveProgress())
          : null;
    } catch (_) {
      if (mounted) setState(() => _error = 'This file could not be played in the browser.');
    }
  }

  void _attachChewie({Duration startAt = Duration.zero}) {
    final vp = _vp!;
    _chewie?.dispose();
    _chewie = ChewieController(
      videoPlayerController: vp,
      autoPlay: true,
      looping: false,
      allowFullScreen: true,
      allowPlaybackSpeedChanging: true,
      startAt: startAt,
      aspectRatio: vp.value.aspectRatio == 0 ? 16 / 9 : vp.value.aspectRatio,
      subtitle: _subtitles,
      subtitleBuilder: (context, dynamic sub) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Text(
          sub is Subtitle ? sub.text : sub.toString(),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            backgroundColor: Colors.black54,
          ),
        ),
      ),
      materialProgressColors: ChewieProgressColors(
        playedColor: kAccent,
        handleColor: kAccent,
        bufferedColor: Colors.white30,
        backgroundColor: Colors.white24,
      ),
      placeholder: Container(color: Colors.black),
      errorBuilder: (context, msg) => _errorView(),
    );
  }

  Future<void> _switchQuality(VideoQuality q) async {
    if (q.url == _currentUrl) return;
    final pos = _vp?.value.position ?? Duration.zero;
    final old = _vp;
    _chewie?.dispose();
    _chewie = null;
    setState(() => _ready = false);
    await old?.dispose();
    _vp = null;
    _currentUrl = q.url;
    await _init(startAt: pos);
  }

  void _saveProgress() {
    final vp = _vp;
    if (!_tracking || vp == null || !vp.value.isInitialized) return;
    _personal.saveProgress(
      refId: widget.url,
      kind: widget.trackKind,
      title: widget.title,
      posterUrl: widget.trackPoster,
      playUrl: widget.url,
      downloadUrl: widget.downloadLink,
      position: vp.value.position.inSeconds,
      duration: vp.value.duration.inSeconds,
    );
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    if (_tracking && (_vp?.value.isInitialized ?? false)) _saveProgress();
    AndroidPip.setAllowed(false);
    _chewie?.dispose();
    _vp?.dispose();
    super.dispose();
  }

  Future<void> _download() async {
    await launchUrl(Uri.parse(widget.downloadLink ?? widget.url),
        webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication);
  }

  Future<void> _pip() async {
    if (AndroidPip.supported) {
      final ok = await AndroidPip.enter();
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Enable Picture-in-Picture for StreamVerse in your phone settings.')),
        );
      }
      return;
    }
    try {
      await enterPip();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Picture-in-picture is not available here.')),
        );
      }
    }
  }

  /// Keyboard shortcuts: space play/pause, ←/→ seek 10s, ↑/↓ volume,
  /// M mute, F fullscreen.
  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final vp = _vp;
    if (vp == null || !vp.value.isInitialized) return KeyEventResult.ignored;
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.mediaPlayPause) {
      vp.value.isPlaying ? vp.pause() : vp.play();
    } else if (k == LogicalKeyboardKey.arrowRight) {
      vp.seekTo(vp.value.position + const Duration(seconds: 10));
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      vp.seekTo(vp.value.position - const Duration(seconds: 10));
    } else if (k == LogicalKeyboardKey.arrowUp) {
      vp.setVolume((vp.value.volume + 0.1).clamp(0.0, 1.0));
    } else if (k == LogicalKeyboardKey.arrowDown) {
      vp.setVolume((vp.value.volume - 0.1).clamp(0.0, 1.0));
    } else if (k == LogicalKeyboardKey.keyM) {
      vp.setVolume(vp.value.volume > 0 ? 0 : 1);
    } else if (k == LogicalKeyboardKey.keyF) {
      _chewie?.toggleFullScreen();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AndroidPip.inPip,
      builder: (context, inPip, _) => inPip ? _pipView() : _fullView(context),
    );
  }

  /// Pure video filling the floating PiP window — no app bar or controls.
  Widget _pipView() {
    final vp = _vp;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: (vp != null && vp.value.isInitialized)
            ? AspectRatio(
                aspectRatio: vp.value.aspectRatio == 0 ? 16 / 9 : vp.value.aspectRatio,
                child: VideoPlayer(vp),
              )
            : const SizedBox.shrink(),
      ),
    );
  }

  Widget _fullView(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (pipSupported || AndroidPip.supported)
            IconButton(
              tooltip: 'Picture-in-picture',
              icon: const Icon(Icons.picture_in_picture_alt_outlined),
              onPressed: _pip,
            ),
          if (widget.qualities.length > 1)
            PopupMenuButton<VideoQuality>(
              tooltip: 'Quality',
              icon: const Icon(Icons.high_quality_outlined),
              onSelected: _switchQuality,
              itemBuilder: (_) => [
                for (final q in widget.qualities)
                  PopupMenuItem(
                    value: q,
                    child: Row(
                      children: [
                        Icon(
                          q.url == _currentUrl ? Icons.check : Icons.hd_outlined,
                          size: 18,
                          color: q.url == _currentUrl ? kAccent : kMuted,
                        ),
                        const SizedBox(width: 8),
                        Text(q.label),
                      ],
                    ),
                  ),
              ],
            ),
          IconButton(
            tooltip: 'Download',
            onPressed: _download,
            icon: const Icon(Icons.download_rounded),
          ),
        ],
      ),
      body: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: Center(
          child: _error != null
              ? _errorView()
              : (_ready && _chewie != null)
                  ? Chewie(controller: _chewie!)
                  : const CircularProgressIndicator(),
        ),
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
