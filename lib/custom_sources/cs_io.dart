import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<File> _file() async {
  final dir = await getApplicationDocumentsDirectory();
  return File('${dir.path}/custom_sources.json');
}

Future<Map<String, String>> csLoad() async {
  try {
    final f = await _file();
    if (!await f.exists()) return {};
    final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    return m.map((k, v) => MapEntry(k, v.toString()));
  } catch (_) {
    return {};
  }
}

Future<void> csSave(Map<String, String> map) async {
  try {
    final f = await _file();
    await f.writeAsString(jsonEncode(map));
  } catch (_) {}
}
