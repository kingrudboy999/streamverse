import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../models/video_quality.dart';
import '../screens/player_screen.dart';
import '../theme.dart';

/// MovieBox-style inline preview player: plays the movie in-place at the top of
/// the detail screen (16:9, letterboxed so nothing is cropped). Tapping expand
/// opens the full-screen player at the same position. Does NOT auto-jump to
/// full screen when the user presses play.
class InlinePlayer extends StatefulWidget {
  final String? streamUrl; // null while the parent is still resolving
  final String title;
  final String poster;
  final String? downloadLink;
  final List<VideoQuality> qualities;
  final String? subtitleUrl;
  final String? trackKind;
  final bool resolving;

  /// Optional lazy resolver. When [streamUrl] is null and this is provided,
  /// tapping play asks the parent to resolve a source (e.g. AnimeDoc, which is
  /// quota-limited, so we only spend quota on real intent). Once the parent
  /// sets [streamUrl] the player starts automatically.
  final Future<void> Function()? onRequestResolve;

  const InlinePlayer({
    super.key,
    required this.streamUrl,
    required this.title,
    required this.poster,
    this.downloadLink,
    this.qualities = const [],
    this.subtitleUrl,
    this.trackKind,
    this.resolving = false,
    this.onRequestResolve,
  });

  @override
  State<InlinePlayer> createState() => _InlinePlayerState();
}

class _InlinePlayerState extends State<InlinePlayer> {
  VideoPlayerController? _vp;
  bool _started = false;
  bool _ready = false;
  bool _controls = true;
  bool _muted = false;
  bool _error = false;
  bool _awaiting = false; // waiting for parent lazy-resolve to deliver a URL
  Timer? _hide;

  @override
  void didUpdateWidget(covariant InlinePlayer old) {
    super.didUpdateWidget(old);
    if (_awaiting && !_started) {
      if (widget.streamUrl != null) {
        // Parent resolved a source — start playback automatically.
        _awaiting = false;
        _play();
      } else if (old.resolving && !widget.resolving) {
        // Resolve finished without a URL — reset to the poster/play state.
        setState(() => _awaiting = false);
      }
    }
  }

  Future<void> _requestResolve() async {
    final cb = widget.onRequestResolve;
    if (cb == null || _awaiting) return;
    setState(() => _awaiting = true);
    await cb();
  }

  Future<void> _play() async {
    final url = widget.streamUrl;
    if (url == null || _started) return;
    setState(() => _started = true);
    try {
      final vp = VideoPlayerController.networkUrl(Uri.parse(url));
      await vp.initialize();
      if (!mounted) {
        await vp.dispose();
        return;
      }
      vp.addListener(_tick);
      await vp.play();
      _vp = vp;
      setState(() => _ready = true);
      _scheduleHide();
    } catch (_) {
      if (mounted) setState(() => _error = true);
    }
  }

  void _tick() {
    if (mounted && _controls) setState(() {});
  }

  void _scheduleHide() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 3), () {
      if (mounted && (_vp?.value.isPlaying ?? false)) setState(() => _controls = false);
    });
  }

  void _toggleControls() {
    setState(() => _controls = !_controls);
    if (_controls) _scheduleHide();
  }

  void _togglePlay() {
    final vp = _vp;
    if (vp == null) return;
    setState(() => vp.value.isPlaying ? vp.pause() : vp.play());
    _scheduleHide();
  }

  Future<void> _expand() async {
    final url = widget.streamUrl;
    if (url == null) return;
    final at = _vp?.value.position ?? Duration.zero;
    _vp?.pause();
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PlayerScreen(
        url: url,
        title: widget.title,
        downloadLink: widget.downloadLink,
        qualities: widget.qualities,
        subtitleUrl: widget.subtitleUrl,
        track: true,
        trackKind: widget.trackKind,
        trackPoster: widget.poster,
        startAt: at,
      ),
    ));
  }

  static String _fmt(Duration d) {
    final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return h > 0 ? '${two(h)}:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  @override
  void dispose() {
    _hide?.cancel();
    _vp?.removeListener(_tick);
    _vp?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ColoredBox(
        color: Colors.black,
        child: _started ? _playerView() : _posterView(),
      ),
    );
  }

  Widget _posterView() {
    return Stack(fit: StackFit.expand, children: [
      if (widget.poster.isNotEmpty)
        CachedNetworkImage(
          imageUrl: widget.poster,
          fit: BoxFit.cover,
          errorWidget: (_, __, ___) => const ColoredBox(color: kSurfaceAlt),
        ),
      const DecoratedBox(
        decoration: BoxDecoration(color: Colors.black26),
      ),
      Builder(builder: (_) {
        // A tap can either start a resolved stream, or (when lazy) ask the
        // parent to resolve one first.
        final canPlayNow = widget.streamUrl != null;
        final canResolve = widget.streamUrl == null && widget.onRequestResolve != null;
        final busy = widget.resolving || _awaiting;
        if (busy) return const Center(child: CircularProgressIndicator(color: Colors.white));
        final enabled = canPlayNow || canResolve;
        return Center(
          child: GestureDetector(
            onTap: !enabled
                ? null
                : canPlayNow
                    ? _play
                    : _requestResolve,
            child: Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: enabled ? kAccent : Colors.white24,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.play_arrow, color: Colors.white, size: 38),
            ),
          ),
        );
      }),
    ]);
  }

  Widget _playerView() {
    final vp = _vp;
    if (_error) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.error_outline, color: kMuted, size: 36),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _expand,
            child: const Text('Open in full screen'),
          ),
        ]),
      );
    }
    if (!_ready || vp == null) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _toggleControls,
      child: Stack(fit: StackFit.expand, children: [
        Center(
          child: AspectRatio(
            aspectRatio: vp.value.aspectRatio == 0 ? 16 / 9 : vp.value.aspectRatio,
            child: VideoPlayer(vp),
          ),
        ),
        AnimatedOpacity(
          opacity: _controls ? 1 : 0,
          duration: const Duration(milliseconds: 200),
          child: IgnorePointer(
            ignoring: !_controls,
            child: _overlay(vp),
          ),
        ),
      ]),
    );
  }

  Widget _overlay(VideoPlayerController vp) {
    return Container(
      color: Colors.black26,
      child: Column(children: [
        // top-right: mute + expand
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          IconButton(
            icon: Icon(_muted ? Icons.volume_off : Icons.volume_up, color: Colors.white, size: 20),
            onPressed: () {
              setState(() => _muted = !_muted);
              vp.setVolume(_muted ? 0 : 1);
              _scheduleHide();
            },
          ),
          IconButton(
            tooltip: 'Full screen',
            icon: const Icon(Icons.fullscreen, color: Colors.white),
            onPressed: _expand,
          ),
        ]),
        const Spacer(),
        Center(
          child: GestureDetector(
            onTap: _togglePlay,
            child: Container(
              width: 52, height: 52,
              decoration: const BoxDecoration(color: Colors.black45, shape: BoxShape.circle),
              child: Icon(vp.value.isPlaying ? Icons.pause : Icons.play_arrow,
                  color: Colors.white, size: 32),
            ),
          ),
        ),
        const Spacer(),
        // bottom: seek + times
        ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: vp,
          builder: (context, v, _) {
            final double dur = v.duration.inMilliseconds > 0 ? v.duration.inMilliseconds.toDouble() : 1.0;
            double pos = v.position.inMilliseconds.toDouble();
            if (pos > dur) pos = dur;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(children: [
                Text(_fmt(v.position), style: const TextStyle(color: Colors.white, fontSize: 11)),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 2.5,
                      activeTrackColor: kAccent,
                      inactiveTrackColor: Colors.white30,
                      thumbColor: kAccent,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                    ),
                    child: Slider(
                      min: 0, max: dur, value: pos,
                      onChanged: (val) => vp.seekTo(Duration(milliseconds: val.toInt())),
                      onChangeEnd: (_) => _scheduleHide(),
                    ),
                  ),
                ),
                Text(_fmt(v.duration), style: const TextStyle(color: Colors.white, fontSize: 11)),
              ]),
            );
          },
        ),
        const SizedBox(height: 4),
      ]),
    );
  }
}
