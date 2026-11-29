import 'package:flutter/foundation.dart';

/// Builds media URLs. On the web we route through our same-origin Edge proxy
/// (`/api/*`) because archive.org's image/video endpoints omit CORS headers,
/// which CanvasKit requires. On mobile/desktop there is no CORS restriction,
/// so we hit archive.org directly.

String posterUrl(String identifier) {
  if (kIsWeb) {
    return Uri.base
        .resolve('/api/img?id=${Uri.encodeQueryComponent(identifier)}')
        .toString();
  }
  return 'https://archive.org/services/img/$identifier';
}

String streamUrl(String identifier, String fileName) {
  if (kIsWeb) {
    return Uri.base
        .resolve('/api/stream?id=${Uri.encodeQueryComponent(identifier)}'
            '&file=${Uri.encodeQueryComponent(fileName)}')
        .toString();
  }
  return 'https://archive.org/download/$identifier/${Uri.encodeComponent(fileName)}';
}

/// Direct archive.org link, used for the Download action (lets the browser
/// download straight from the source instead of through our proxy).
String downloadUrl(String identifier, String fileName) {
  return 'https://archive.org/download/$identifier/${Uri.encodeComponent(fileName)}';
}
