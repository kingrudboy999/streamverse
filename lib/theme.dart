import 'package:flutter/material.dart';

/// StreamVerse design tokens — original red accent, cinematic dark surfaces.
const Color kAccent = Color(0xFFE50914); // signature red
const Color kAccentSoft = Color(0xFFB00710); // gradient partner (deep red)
const Color kAccent2 = Color(0xFFFF5252); // red highlight
const Color kBackground = Color(0xFF0B0B0F); // near-black
const Color kSurface = Color(0xFF17171F); // cards / sheets
const Color kSurfaceAlt = Color(0xFF20202B); // chips / wells
const Color kMuted = Color(0xFF9A9AA7); // secondary text

/// Brand gradient used for the logo, primary accents and highlights.
const LinearGradient kBrandGradient = LinearGradient(
  colors: [kAccent, kAccentSoft],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

// Spacing / radius tokens for consistency.
const double kRadius = 12;
const double kGap = 12;

ThemeData buildTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: kBackground,
    colorScheme: base.colorScheme.copyWith(
      primary: kAccent,
      secondary: kAccentSoft,
      tertiary: kAccent2,
      surface: kSurface,
      background: kBackground,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: Colors.white,
        letterSpacing: 0.2,
      ),
    ),
    textTheme: base.textTheme
        .apply(bodyColor: Colors.white, displayColor: Colors.white)
        .copyWith(
          titleLarge: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
          titleMedium: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
        ),
    cardColor: kSurface,
    iconTheme: const IconThemeData(color: Colors.white),
    dividerColor: kSurfaceAlt,
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: kAccent),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: kSurfaceAlt,
      contentTextStyle: TextStyle(color: Colors.white),
      behavior: SnackBarBehavior.floating,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: kSurface,
      indicatorColor: kAccent.withValues(alpha: 0.28),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 11.5,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? Colors.white : kMuted,
          )),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? Colors.white : kMuted,
          )),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: kAccent,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRadius)),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: kSurfaceAlt,
      side: BorderSide.none,
      labelStyle: const TextStyle(color: Colors.white),
    ),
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
