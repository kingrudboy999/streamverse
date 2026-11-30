/// Non-web fallback: web push via the browser Push API isn't available.
bool pushSupported() => false;

Future<String> pushGetToken() async => '';
