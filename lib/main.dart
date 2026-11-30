import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_nav.dart';
import 'auth/firebase_auth_service.dart';
import 'data_saver.dart';
import 'notifications/notif_service.dart';
import 'push/push_platform.dart';
import 'screens/splash_screen.dart';
import 'supabase_config.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Native Firebase (Android) — reads google-services.json. Web uses the
  // Firebase JS SDK directly (web/firebase-auth.js), so it is skipped here.
  if (!kIsWeb) {
    try {
      await Firebase.initializeApp();
      pushPlatformInit(); // register the FCM background handler (native)
    } catch (_) {}
  }
  try {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  } catch (_) {
    // App still works for Current + Classics even if the backend is unreachable.
  }
  await DataSaver.instance.load();
  runApp(const StreamVerseApp());
  // Automated movie notifications (native only; web is a no-op). Fire-and-forget
  // so startup isn't delayed. Auto-requests OS permission + schedules background
  // work; deep-links a cold-start tap into the movie screen.
  NotificationService().bootstrap();
  NotificationService().handleLaunch();
  // If a Google/Firebase session was restored but the Supabase session wasn't,
  // re-establish the Supabase link so watchlist/ratings work. Fire-and-forget.
  FirebaseAuthService().ensureSupabaseLinked();
}

class StreamVerseApp extends StatelessWidget {
  const StreamVerseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StreamVerse',
      debugShowCheckedModeBanner: false,
      navigatorKey: appNavigatorKey,
      theme: buildTheme(),
      home: const SplashScreen(),
    );
  }
}
