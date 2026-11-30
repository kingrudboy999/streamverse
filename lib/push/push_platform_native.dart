import 'package:firebase_messaging/firebase_messaging.dart';

/// Native (Android/iOS) push via firebase_messaging (real FCM — reads
/// google-services.json). No VAPID needed on native.

/// Background isolate handler. FCM "notification" messages are shown by the
/// system automatically when the app is backgrounded, so this can be a no-op;
/// it just has to exist and be registered.
@pragma('vm:entry-point')
Future<void> _bgHandler(RemoteMessage message) async {}

void pushPlatformInit() {
  FirebaseMessaging.onBackgroundMessage(_bgHandler);
}

bool pushSupported() => true;

/// Requests notification permission and returns the FCM token, '' if none, or
/// 'ERR:<reason>' (e.g. 'ERR:denied').
Future<String> pushGetToken() async {
  try {
    final m = FirebaseMessaging.instance;
    final settings = await m.requestPermission(alert: true, badge: true, sound: true);
    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      return 'ERR:denied';
    }
    final token = await m.getToken();
    return token ?? '';
  } catch (e) {
    return 'ERR:$e';
  }
}
