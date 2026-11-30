import 'dart:async';
import 'package:flutter/foundation.dart';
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

/// Full-screen video player with a custom MovieBox-style control HUD built
/// directly on [VideoPlayerController]. Preserves all existing behaviour:
/// quality switching, subtitles, Continue-Watching progress (save + resume),
/// Picture-in-Picture, keyboard shortcuts, and the download fallback.
class PlayerScreen extends StatefulWidget {
  final String url;
  final String title;
  final String? downloadLink;
  final bool track;
  final String? trackKind;
  final String? trackPoster;

  /// Optional alternate qualities (highest first).
  final List<VideoQuality> qualities;

  /// Optional subtitle file URL (.vtt or .srt) shown as captions.
  final String? subtitleUrl;

  /// Start position (used when expanding from the inline preview player).
  final Duration? startAt;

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
    this.startAt,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  VideoPlayerController? _vp;
  final _personal = PersonalizationService();
  bool _ready = false;
  String? _error;
  Timer? _saveTimer;
  Timer? _hideTimer;

  late String _currentUrl;
  ClosedCaptionFile? _captionFile;
  bool _subsOn = true;

  bool _controlsVisible = true;
  bool _locked = false;
  BoxFit _fit = BoxFit.contain;
  double _speed = 1.0;
  double? _dragMs; // while scrubbing

  static const _speeds = [1.0, 1.25, 1.5, 2.0];

  bool get _tracking => widget.track && _personal.isSignedIn;

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.url;
    AndroidPip.setAllowed(true);
    if (!kIsWeb) {
      SystemChrome.setPreferredOrientations(
          [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
    _loadSubtitles();
    _init(resumeFromSaved: true, startAt: widget.startAt ?? Duration.zero);
  }

  Future<void> _loadSubtitles() async {
    final sub = widget.subtitleUrl;
    if (sub == null || sub.isEmpty) return;
    try {
      final res = await http.get(Uri.parse(sub));
      if (res.statusCode != 200) return;
      final body = res.body;
      _captionFile = sub.toLowerCase().contains('.srt')
          ? SubRipCaptionFile(body)
          : WebVTTCaptionFile(body);
      final vp = _vp;
      if (vp != null && vp.value.isInitialized && _subsOn) {
        await vp.setClosedCaptionFile(Future.value(_captionFile!));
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
      if (_captionFile != null && _subsOn) {
        await vp.setClosedCaptionFile(Future.value(_captionFile!));
      }
      await vp.setPlaybackSpeed(_speed);
      if (begin > Duration.zero) await vp.seekTo(begin);
      await vp.play();
      vp.addListener(_onVpTick);
      _vp = vp;
      setState(() => _ready = true);
      _saveTimer ??= _tracking
          ? Timer.periodic(const Duration(seconds: 10), (_) => _saveProgress())
          : null;
      _scheduleHide();
    } catch (_) {
      if (mounted) {
        setState(() => _error = kIsWeb
            ? 'This file could not be played in the browser.'
            : 'This file could not be played.');
      }
    }
  }

  void _onVpTick() {
    // Rebuild lightly for control state (play/pause, captions); the progress bar
    // uses its own ValueListenableBuilder.
    if (mounted && _controlsVisible) setState(() {});
  }

  Future<void> _switchQuality(VideoQuality q) async {
    if (q.url == _currentUrl) return;
    final pos = _vp?.value.position ?? Duration.zero;
    final old = _vp;
    setState(() => _ready = false);
    old?.removeListener(_onVpTick);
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
    _hideTimer?.cancel();
    if (_tracking && (_vp?.value.isInitialized ?? false)) _saveProgress();
    AndroidPip.setAllowed(false);
    _vp?.removeListener(_onVpTick);
    _vp?.dispose();
    if (!kIsWeb) {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  // ---- control helpers ----
  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && (_vp?.value.isPlaying ?? false)) setState(() => _controlsVisible = false);
    });
  }

  void _toggleControls() {
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) _scheduleHide();
  }

  void _togglePlay() {
    final vp = _vp;
    if (vp == null) return;
    setState(() => vp.value.isPlaying ? vp.pause() : vp.play());
    _scheduleHide();
  }

  void _seekBy(int seconds) {
    final vp = _vp;
    if (vp == null) return;
    var target = vp.value.position + Duration(seconds: seconds);
    if (target < Duration.zero) target = Duration.zero;
    if (target > vp.value.duration) target = vp.value.duration;
    vp.seekTo(target);
    _scheduleHide();
  }

  void _cycleSpeed() {
    final i = _speeds.indexOf(_speed);
    _speed = _speeds[(i + 1) % _speeds.length];
    _vp?.setPlaybackSpeed(_speed);
    setState(() {});
    _scheduleHide();
  }

  void _toggleFit() {
    setState(() => _fit = _fit == BoxFit.contain ? BoxFit.cover : BoxFit.contain);
    _scheduleHide();
  }

  Future<void> _download() async {
    await launchUrl(Uri.parse(widget.downloadLink ?? widget.url),
        webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication);
  }

  Future<void> _pip() async {
    if (AndroidPip.supported) {
      final ok = await AndroidPip.enter();
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Enable Picture-in-Picture for StreamVerse in your phone settings.')));
      }
      return;
    }
    try {
      await enterPip();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Picture-in-picture is not available here.')));
      }
    }
  }

  void _openQualitySheet() {
    if (widget.qualities.length < 2) return;
    _showSheet('Quality', [
      for (final q in widget.qualities)
        _sheetTile(q.label, selected: q.url == _currentUrl, onTap: () {
          Navigator.pop(context);
          _switchQuality(q);
        }),
    ]);
  }

  void _openSpeedSheet() {
    _showSheet('Playback speed', [
      for (final s in _speeds)
        _sheetTile('${s == s.roundToDouble() ? s.toInt() : s}x', selected: s == _speed, onTap: () {
          Navigator.pop(context);
          setState(() => _speed = s);
          _vp?.setPlaybackSpeed(s);
        }),
    ]);
  }

  void _openLanguageSheet() {
    _showSheet('Subtitles & audio', [
      if (widget.subtitleUrl != null && widget.subtitleUrl!.isNotEmpty)
        _sheetTile(_subsOn ? 'Subtitles: On' : 'Subtitles: Off', selected: _subsOn, onTap: () {
          Navigator.pop(context);
          setState(() => _subsOn = !_subsOn);
          _vp?.setClosedCaptionFile((_subsOn && _captionFile != null) ? Future.value(_captionFile!) : null);
        })
      else
        _sheetTile('No subtitles available', selected: false, onTap: () => Navigator.pop(context)),
      _sheetTile('Audio: Default track', selected: true, onTap: () => Navigator.pop(context)),
    ]);
  }

  void _showSheet(String title, List<Widget> children) {
    _hideTimer?.cancel();
    showModalBottomSheet(
      context: context,
      backgroundColor: kSurface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(title,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Colors.white)),
            ),
          ),
          ...children,
          const SizedBox(height: 8),
        ]),
      ),
    ).whenComplete(() { if (mounted) _scheduleHide(); });
  }

  Widget _sheetTile(String label, {required bool selected, required VoidCallback onTap}) => ListTile(
        onTap: onTap,
        leading: Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: selected ? kAccent : kMuted),
        title: Text(label, style: const TextStyle(color: Colors.white)),
      );

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final vp = _vp;
    if (vp == null || !vp.value.isInitialized) return KeyEventResult.ignored;
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.mediaPlayPause) {
      _togglePlay();
    } else if (k == LogicalKeyboardKey.arrowRight) {
      _seekBy(10);
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      _seekBy(-10);
    } else if (k == LogicalKeyboardKey.arrowUp) {
      vp.setVolume((vp.value.volume + 0.1).clamp(0.0, 1.0));
    } else if (k == LogicalKeyboardKey.arrowDown) {
      vp.setVolume((vp.value.volume - 0.1).clamp(0.0, 1.0));
    } else if (k == LogicalKeyboardKey.keyM) {
      vp.setVolume(vp.value.volume > 0 ? 0 : 1);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  static String _fmt(Duration d) {
    final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return h > 0 ? '${two(h)}:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AndroidPip.inPip,
      builder: (context, inPip, _) => inPip ? _pipView() : _fullView(context),
    );
  }

  Widget _pipView() {
    final vp = _vp;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: (vp != null && vp.value.isInitialized)
            ? AspectRatio(
                aspectRatio: vp.value.aspectRatio == 0 ? 16 / 9 : vp.value.aspectRatio,
                child: VideoPlayer(vp))
            : const SizedBox.shrink(),
      ),
    );
  }

  Widget _fullView(BuildContext context) {
    final vp = _vp;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggleControls,
          child: Stack(fit: StackFit.expand, children: [
            // Video
            if (_error != null)
              _errorView()
            else if (_ready && vp != null)
              _videoLayer(vp)
            else
              const Center(child: CircularProgressIndicator(color: kAccent)),
            // Captions
            if (_error == null && _ready && vp != null && _subsOn)
              _captionOverlay(vp),
            // HUD
            if (_error == null && _ready && vp != null)
              _locked ? _lockedHud() : _hud(vp),
          ]),
        ),
      ),
    );
  }

  Widget _videoLayer(VideoPlayerController vp) {
    final size = vp.value.size;
    if (_fit == BoxFit.cover && size.width > 0 && size.height > 0) {
      return SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(width: size.width, height: size.height, child: VideoPlayer(vp)),
        ),
      );
    }
    return Center(
      child: AspectRatio(
        aspectRatio: vp.value.aspectRatio == 0 ? 16 / 9 : vp.value.aspectRatio,
        child: VideoPlayer(vp),
      ),
    );
  }

  Widget _captionOverlay(VideoPlayerController vp) {
    final text = vp.value.caption.text;
    if (text.isEmpty) return const SizedBox.shrink();
    return Positioned(
      left: 0, right: 0, bottom: _controlsVisible ? 96 : 28,
      child: Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          color: Colors.black54,
          child: Text(text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 16)),
        ),
      ),
    );
  }

  Widget _lockedHud() => AnimatedOpacity(
        opacity: _controlsVisible ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: _roundBtn(Icons.lock_outline, 'Unlock', () {
              setState(() => _locked = false);
              _scheduleHide();
            }),
          ),
        ),
      );

  Widget _hud(VideoPlayerController vp) {
    return AnimatedOpacity(
      opacity: _controlsVisible ? 1 : 0,
      duration: const Duration(milliseconds: 200),
      child: IgnorePointer(
        ignoring: !_controlsVisible,
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black54, Colors.transparent, Colors.transparent, Colors.black87],
              stops: [0, 0.25, 0.65, 1],
            ),
          ),
          child: Column(children: [
            _topBar(),
            Expanded(child: _centerControls(vp)),
            _bottomBar(vp),
          ]),
        ),
      ),
    );
  }

  Widget _topBar() => SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 8, 0),
          child: Row(children: [
            IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: Text(widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
            ),
            if (pipSupported || AndroidPip.supported)
              IconButton(
                tooltip: 'Picture-in-picture',
                icon: const Icon(Icons.picture_in_picture_alt_outlined, color: Colors.white),
                onPressed: _pip,
              ),
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.settings_outlined, color: Colors.white),
              onPressed: _openSettingsSheet,
            ),
            IconButton(
              tooltip: 'Help',
              icon: const Icon(Icons.help_outline, color: Colors.white),
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('Tap to show/hide controls • ±10s skip • lock to disable touches'))),
            ),
          ]),
        ),
      );

  Widget _centerControls(VideoPlayerController vp) {
    final playing = vp.value.isPlaying;
    final buffering = vp.value.isBuffering;
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      // Lock (left)
      Padding(
        padding: const EdgeInsets.only(right: 28),
        child: _roundBtn(Icons.lock_outline, 'Lock', () {
          setState(() { _locked = true; _controlsVisible = true; });
          _scheduleHide();
        }),
      ),
      _roundBtn(Icons.replay_10, 'Back 10s', () => _seekBy(-10)),
      const SizedBox(width: 20),
      GestureDetector(
        onTap: _togglePlay,
        child: Container(
          width: 64, height: 64,
          decoration: const BoxDecoration(color: kAccent, shape: BoxShape.circle),
          child: buffering
              ? const Padding(padding: EdgeInsets.all(18), child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
              : Icon(playing ? Icons.pause : Icons.play_arrow, color: Colors.white, size: 38),
        ),
      ),
      const SizedBox(width: 20),
      _roundBtn(Icons.forward_10, 'Forward 10s', () => _seekBy(10)),
      const SizedBox(width: 28 + 44),
    ]);
  }

  Widget _bottomBar(VideoPlayerController vp) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // Seek bar + times
          ValueListenableBuilder<VideoPlayerValue>(
            valueListenable: vp,
            builder: (context, v, _) {
              final double dur =
                  v.duration.inMilliseconds > 0 ? v.duration.inMilliseconds.toDouble() : 1.0;
              double pos = _dragMs ?? v.position.inMilliseconds.toDouble();
              if (pos < 0) pos = 0;
              if (pos > dur) pos = dur;
              return Row(children: [
                Text(_fmt(Duration(milliseconds: pos.toInt())),
                    style: const TextStyle(color: Colors.white, fontSize: 12)),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      activeTrackColor: kAccent,
                      inactiveTrackColor: Colors.white30,
                      thumbColor: kAccent,
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                    ),
                    child: Slider(
                      min: 0, max: dur, value: pos,
                      onChangeStart: (_) => _hideTimer?.cancel(),
                      onChanged: (val) => setState(() => _dragMs = val),
                      onChangeEnd: (val) {
                        vp.seekTo(Duration(milliseconds: val.toInt()));
                        setState(() => _dragMs = null);
                        _scheduleHide();
                      },
                    ),
                  ),
                ),
                Text(_fmt(v.duration),
                    style: const TextStyle(color: Colors.white, fontSize: 12)),
              ]);
            },
          ),
          // Quick toggles
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            _pill(_fit == BoxFit.cover ? Icons.fit_screen : Icons.aspect_ratio,
                _fit == BoxFit.cover ? 'Fill' : 'Fit', _toggleFit),
            _pill(Icons.subtitles_outlined, 'Language', _openLanguageSheet),
            _pill(Icons.speed,
                '${_speed == _speed.roundToDouble() ? _speed.toInt() : _speed}x', _cycleSpeed),
            _pill(Icons.high_quality_outlined, _currentQualityLabel(), _openQualitySheet),
          ]),
        ]),
      ),
    );
  }

  String _currentQualityLabel() {
    for (final q in widget.qualities) {
      if (q.url == _currentUrl) return q.label;
    }
    return 'Quality';
  }

  void _openSettingsSheet() => _showSheet('Settings', [
        _sheetTile('Playback speed  (${_speed == _speed.roundToDouble() ? _speed.toInt() : _speed}x)',
            selected: false, onTap: () { Navigator.pop(context); _openSpeedSheet(); }),
        if (widget.qualities.length > 1)
          _sheetTile('Quality  (${_currentQualityLabel()})',
              selected: false, onTap: () { Navigator.pop(context); _openQualitySheet(); }),
        _sheetTile('Subtitles & audio', selected: false, onTap: () { Navigator.pop(context); _openLanguageSheet(); }),
        _sheetTile(_fit == BoxFit.cover ? 'Aspect: Fill' : 'Aspect: Fit',
            selected: false, onTap: () { Navigator.pop(context); _toggleFit(); }),
      ]);

  Widget _roundBtn(IconData icon, String tip, VoidCallback onTap) => Semantics(
        label: tip,
        button: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: Colors.black38, shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 24),
          ),
        ),
      );

  Widget _pill(IconData icon, String label, VoidCallback onTap) => TextButton.icon(
        onPressed: onTap,
        style: TextButton.styleFrom(foregroundColor: Colors.white),
        icon: Icon(icon, size: 18, color: Colors.white),
        label: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12.5)),
      );

  Widget _errorView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: kMuted, size: 48),
              const SizedBox(height: 12),
              Text(_error ?? 'This file could not be played.',
                  textAlign: TextAlign.center, style: const TextStyle(color: kMuted)),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _download,
                icon: const Icon(Icons.download_rounded),
                label: const Text('Download instead'),
              ),
            ],
          ),
        ),
      );
}
