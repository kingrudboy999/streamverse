import 'dart:convert';
import 'dart:html' as html;

const String _key = 'sv_custom_sources';

Future<Map<String, String>> csLoad() async {
  final raw = html.window.localStorage[_key];
  if (raw == null || raw.isEmpty) return {};
  try {
    final m = jsonDecode(raw) as Map<String, dynamic>;
    return m.map((k, v) => MapEntry(k, v.toString()));
  } catch (_) {
    return {};
  }
}

Future<void> csSave(Map<String, String> map) async {
  html.window.localStorage[_key] = jsonEncode(map);
}
