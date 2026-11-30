import 'dart:js_interop';

/// Bindings to the JS shim defined in web/push.js.
@JS('streamversePushSupported')
external JSBoolean _supported();

@JS('streamverseGetToken')
external JSPromise<JSString> _getToken();

bool pushSupported() {
  try {
    return _supported().toDart;
  } catch (_) {
    return false;
  }
}

/// Returns the FCM registration token, '' for none, or 'ERR:<reason>'.
Future<String> pushGetToken() async {
  try {
    final r = await _getToken().toDart;
    return r.toDart;
  } catch (e) {
    return 'ERR:$e';
  }
}

/// Web init is handled by web/push.js (loaded from index.html).
void pushPlatformInit() {}

