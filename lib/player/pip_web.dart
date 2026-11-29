import 'dart:html' as html;

const bool pipSupported = true;

/// Puts the currently-playing <video> element into Picture-in-Picture.
Future<void> enterPip() async {
  final v = html.document.querySelector('video');
  if (v == null) return;
  // requestPictureInPicture is available on Chromium browsers.
  await (v as dynamic).requestPictureInPicture();
}
