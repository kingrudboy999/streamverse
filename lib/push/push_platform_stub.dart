/// Non-web, non-mobile fallback: push via the browser Push API isn't available.
bool pushSupported() => false;

Future<String> pushGetToken() async => '';

void pushPlatformInit() {}
