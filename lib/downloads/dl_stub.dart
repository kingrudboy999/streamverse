import 'package:flutter/widgets.dart';
import 'dl_models.dart';

/// Web stub — no managed downloads (the browser saves files instead).
class AppDownloads extends ChangeNotifier {
  AppDownloads._();
  static final AppDownloads instance = AppDownloads._();

  bool get supported => false;
  List<DlItem> get items => const [];
  Future<void> load() async {}
  Future<void> start({required String url, required String title, String? poster}) async {}
  Future<void> delete(String id) async {}
}

Future<void> playOffline(BuildContext context, DlItem item) async {}
