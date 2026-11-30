/// Platform entry point for Firebase Authentication.
/// Web binds to the JS shim (web/firebase-auth.js); other platforms are no-ops
/// (native Firebase auth needs its own google-services config, not wired yet).
export 'fb_auth_platform_stub.dart'
    if (dart.library.js_interop) 'fb_auth_platform_web.dart'
    if (dart.library.io) 'fb_auth_platform_native.dart';
