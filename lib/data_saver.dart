import 'package:flutter/foundation.dart';

import 'custom_sources/custom_sources.dart';

/// "Data saver" preference — when on, the hero banner shows posters instead of
/// auto-playing video previews. Persisted on-device.
class DataSaver {
  DataSaver._();
  static final DataSaver instance = DataSaver._();
  static const String _key = '__pref_data_saver';

  final ValueNotifier<bool> enabled = ValueNotifier<bool>(false);
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final m = await csLoad();
      enabled.value = m[_key] == 'true';
    } catch (_) {}
  }

  Future<void> setEnabled(bool v) async {
    enabled.value = v;
    try {
      final m = await csLoad();
      m[_key] = v.toString();
      await csSave(m);
    } catch (_) {}
  }
}
