import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'download_manager.dart';

/// Unified download entry point used by all Download buttons.
/// - Android app: enqueues into the managed Download queue.
/// - Web: opens the file URL so the browser downloads it.
Future<void> startDownload(BuildContext context, String url, String fileName) async {
  if (DownloadManager.instance.isSupported) {
    final ok = await DownloadManager.instance.enqueue(url, fileName);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ok ? 'Added to Downloads' : 'Could not start download')),
      );
    }
  } else {
    await launchUrl(Uri.parse(url),
        webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication);
  }
}
