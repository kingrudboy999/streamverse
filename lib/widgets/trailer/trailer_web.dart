// Web: embed the YouTube trailer inline via an <iframe> platform view.
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';

const bool trailerSupportsInline = true;

final Set<String> _registered = {};

Widget youtubeTrailerView(String videoKey) {
  final viewType = 'yt-iframe-$videoKey';
  if (!_registered.contains(viewType)) {
    _registered.add(viewType);
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int _) {
      final iframe = html.IFrameElement()
        ..src =
            'https://www.youtube.com/embed/$videoKey?autoplay=1&rel=0&playsinline=1'
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..allow = 'autoplay; encrypted-media; picture-in-picture; fullscreen'
        ..allowFullscreen = true;
      return iframe;
    });
  }
  return HtmlElementView(viewType: viewType);
}

Future<void> openTrailerExternal(String videoKey) async {
  html.window.open('https://www.youtube.com/watch?v=$videoKey', '_blank');
}
