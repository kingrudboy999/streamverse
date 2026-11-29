import 'package:flutter/material.dart';

import '../theme.dart';
import 'home_screen.dart';

/// Animated brand splash — a fixed 6-second, non-skippable intro that then
/// cross-fades into the home screen.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  static const _duration = Duration(seconds: 6);

  late final AnimationController _c;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<double> _textFade;
  late final Animation<double> _pulse;
  late final Animation<double> _glow;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: _duration);
    _logoFade = CurvedAnimation(parent: _c, curve: const Interval(0.0, 0.18, curve: Curves.easeOut));
    _logoScale = Tween<double>(begin: 0.55, end: 1.0).animate(
      CurvedAnimation(parent: _c, curve: const Interval(0.0, 0.22, curve: Curves.easeOutBack)),
    );
    _textFade = CurvedAnimation(parent: _c, curve: const Interval(0.2, 0.38, curve: Curves.easeOut));
    // Gentle continuous pulse for the rest of the runtime.
    _pulse = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.05), weight: 1),
      TweenSequenceItem(tween: Tween(begin: 1.05, end: 1.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.05), weight: 1),
      TweenSequenceItem(tween: Tween(begin: 1.05, end: 1.0), weight: 1),
    ]).animate(CurvedAnimation(parent: _c, curve: const Interval(0.22, 1.0, curve: Curves.easeInOut)));
    _glow = Tween<double>(begin: 0.25, end: 0.55).animate(
      CurvedAnimation(parent: _c, curve: const Interval(0.22, 1.0, curve: Curves.easeInOut)),
    );

    _c.forward();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            transitionDuration: const Duration(milliseconds: 700),
            pageBuilder: (_, __, ___) => const HomeScreen(),
            transitionsBuilder: (_, anim, __, child) =>
                FadeTransition(opacity: anim, child: child),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      body: Stack(
        children: [
          Center(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final pulse = _c.value > 0.22 ? _pulse.value : 1.0;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Opacity(
                      opacity: _logoFade.value,
                      child: Transform.scale(
                        scale: _logoScale.value * pulse,
                        child: Container(
                          width: 104,
                          height: 104,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [kAccent, Color(0xFFB00710)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(26),
                            boxShadow: [
                              BoxShadow(
                                color: kAccent.withValues(alpha: _glow.value),
                                blurRadius: 36,
                                spreadRadius: 3,
                              ),
                            ],
                          ),
                          child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 64),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Opacity(
                      opacity: _textFade.value,
                      child: const Text(
                        'StreamVerse',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Opacity(
                      opacity: _textFade.value,
                      child: const Text(
                        'Stream · Download · Discover',
                        style: TextStyle(fontSize: 12.5, color: kMuted, letterSpacing: 2),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          // Progress bar across the 6 seconds.
          Positioned(
            left: 40,
            right: 40,
            bottom: 60,
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: _c.value,
                      minHeight: 3,
                      backgroundColor: kSurfaceAlt,
                      valueColor: const AlwaysStoppedAnimation(kAccent),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Opacity(
                    opacity: _textFade.value,
                    child: const Text('Loading your cinema…',
                        style: TextStyle(color: kMuted, fontSize: 11, letterSpacing: 1)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
