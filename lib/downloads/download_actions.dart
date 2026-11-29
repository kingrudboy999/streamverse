import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_downloads.dart';

/// Unified download entry point used by every Download button.
/// - Android/desktop: downloads *inside the app* (streamed to app storage),
///   visible in the Downloads tab, playable offline.
/// - Web: opens the file URL so the browser saves it.
Future<void> startDownload(BuildContext context, String url, String fileName, {String? poster}) async {
  final dm = AppDownloads.instance;
  if (dm.supported) {
    dm.start(url: url, title: fileName, poster: poster); // fire-and-forget; progress in Downloads
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Downloading in the app — see the Downloads tab')),
    );
  } else {
    await launchUrl(Uri.parse(url),
        webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication);
  }
}
