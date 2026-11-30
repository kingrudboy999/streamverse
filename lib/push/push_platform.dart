/// Platform entry point for web push. On web this binds to the JS shim in
/// web/push.js; on native/other it is a no-op (native uses FCM differently and
/// needs its own google-services config, which isn't wired yet).
export 'push_platform_stub.dart'
    if (dart.library.html) 'push_platform_web.dart';
