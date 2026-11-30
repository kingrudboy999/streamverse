/// Non-web fallback: browser-based Firebase Auth isn't available.
bool fbaSupported() => false;
String fbaCurrentUser() => '';
Future<String> fbaWaitForUser() async => '';
Future<String> fbaSignInGoogle() async => 'ERR:unsupported';
Future<String> fbaSignOut() async => '';
