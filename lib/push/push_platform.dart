/// Platform entry point for push.
/// - Web: binds to the Firebase JS SDK shim (web/push.js).
/// - Android/iOS: uses the firebase_messaging plugin (native FCM).
/// - Other: no-op.
export 'push_platform_stub.dart'
    if (dart.library.js_interop) 'push_platform_web.dart'
    if (dart.library.io) 'push_platform_native.dart';
