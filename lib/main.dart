import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'downloads/download_manager.dart';
import 'screens/splash_screen.dart';
import 'supabase_config.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  } catch (_) {
    // App still works for Current + Classics even if the backend is unreachable.
  }
  try {
    await DownloadManager.instance.init(); // no-op on web
  } catch (_) {}
  runApp(const StreamVerseApp());
}

class StreamVerseApp extends StatelessWidget {
  const StreamVerseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StreamVerse',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const SplashScreen(),
    );
  }
}
