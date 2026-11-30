import 'dart:js_interop';

/// Bindings to the JS shim in web/firebase-auth.js.
@JS('fbaSupported')
external JSBoolean _supported();

@JS('fbaCurrentUser')
external JSString _currentUser();

@JS('fbaWaitForUser')
external JSPromise<JSString> _waitForUser();

@JS('fbaSignInGoogle')
external JSPromise<JSString> _signInGoogle();

@JS('fbaSignOut')
external JSPromise<JSString> _signOut();

bool fbaSupported() {
  try {
    return _supported().toDart;
  } catch (_) {
    return false;
  }
}

String fbaCurrentUser() {
  try {
    return _currentUser().toDart;
  } catch (_) {
    return '';
  }
}

Future<String> fbaWaitForUser() async {
  try {
    return (await _waitForUser().toDart).toDart;
  } catch (_) {
    return '';
  }
}

Future<String> fbaSignInGoogle() async {
  try {
    return (await _signInGoogle().toDart).toDart;
  } catch (e) {
    return 'ERR:$e';
  }
}

Future<String> fbaSignOut() async {
  try {
    return (await _signOut().toDart).toDart;
  } catch (_) {
    return '';
  }
}
