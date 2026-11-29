import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Base URL used to build shareable deep links.
String shareBase() =>
    kIsWeb ? Uri.base.origin : 'https://streamverse-pied-phi.vercel.app';

/// Copies a shareable deep link for a title to the clipboard and confirms.
/// Archive titles get a real deep link (`/?a=<id>`) that opens the title.
Future<void> shareLink(BuildContext context,
    {required String title, String? archiveId}) async {
  final base = shareBase();
  final url = archiveId != null && archiveId.isNotEmpty
      ? '$base/?a=${Uri.encodeComponent(archiveId)}'
      : base;
  await Clipboard.setData(ClipboardData(text: url));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Link copied — share "$title" anywhere')),
    );
  }
}
