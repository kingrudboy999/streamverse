import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

/// Mobile/desktop: no inline iframe. Trailers open in the YouTube app/browser.
const bool trailerSupportsInline = false;

Widget youtubeTrailerView(String videoKey) => const SizedBox.shrink();

Future<void> openTrailerExternal(String videoKey) async {
  final uri = Uri.parse('https://www.youtube.com/watch?v=$videoKey');
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
