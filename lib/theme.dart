import 'package:flutter/material.dart';

/// Brand palette for StreamVerse.
const Color kAccent = Color(0xFFE50914); // signature red
const Color kBackground = Color(0xFF0B0B0F);
const Color kSurface = Color(0xFF17171F);
const Color kSurfaceAlt = Color(0xFF20202B);
const Color kMuted = Color(0xFF9A9AA7);

ThemeData buildTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: kBackground,
    colorScheme: base.colorScheme.copyWith(
      primary: kAccent,
      secondary: kAccent,
      surface: kSurface,
      background: kBackground,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: Colors.white,
      displayColor: Colors.white,
    ),
    cardColor: kSurface,
    iconTheme: const IconThemeData(color: Colors.white),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: kAccent),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: _FadeSlideTransitionsBuilder(),
      TargetPlatform.iOS: _FadeSlideTransitionsBuilder(),
      TargetPlatform.macOS: _FadeSlideTransitionsBuilder(),
      TargetPlatform.windows: _FadeSlideTransitionsBuilder(),
      TargetPlatform.linux: _FadeSlideTransitionsBuilder(),
      TargetPlatform.fuchsia: _FadeSlideTransitionsBuilder(),
    }),
  );
}

/// A smooth fade + subtle slide used for all page navigation.
class _FadeSlideTransitionsBuilder extends PageTransitionsBuilder {
  const _FadeSlideTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.035), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }
}
