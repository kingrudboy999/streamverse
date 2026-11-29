import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridge to native Android Picture-in-Picture (see android MainActivity.kt).
/// No-op on web/iOS. Auto-PiP on home-swipe is handled natively via
/// onUserLeaveHint once [setAllowed] is true.
class AndroidPip {
  AndroidPip._();
  static const MethodChannel _ch = MethodChannel('streamverse/pip');

  /// True while the player is shrunk into the floating PiP window.
  static final ValueNotifier<bool> inPip = ValueNotifier<bool>(false);

  static bool _handlerSet = false;

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static void _ensureHandler() {
    if (_handlerSet) return;
    _handlerSet = true;
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'pipChanged') {
        inPip.value = call.arguments == true;
      }
      return null;
    });
  }

  /// Allow auto-PiP when the user swipes to Home (call while the player is up).
  static Future<void> setAllowed(bool value) async {
    if (!supported) return;
    _ensureHandler();
    try {
      await _ch.invokeMethod('setAllowed', value);
    } catch (_) {}
  }

  /// Manually enter PiP now. Returns false if the OS blocked it (e.g. PiP
  /// disabled in system settings on some Tecno/Infinix/Xiaomi builds).
  static Future<bool> enter() async {
    if (!supported) return false;
    _ensureHandler();
    try {
      final ok = await _ch.invokeMethod('enter');
      return ok == true;
    } catch (_) {
      return false;
    }
  }
}
