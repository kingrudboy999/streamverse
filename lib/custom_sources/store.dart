import 'custom_sources.dart';

/// Thin API over the persisted custom-source map, keyed by movie id.
class CustomSources {
  static Future<String?> get(String movieId) async =>
      (await csLoad())[movieId];

  static Future<void> set(String movieId, String url) async {
    final m = await csLoad();
    m[movieId] = url;
    await csSave(m);
  }

  static Future<void> remove(String movieId) async {
    final m = await csLoad();
    m.remove(movieId);
    await csSave(m);
  }
}
