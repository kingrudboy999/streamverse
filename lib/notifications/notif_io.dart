import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../app_nav.dart';
import '../free_movies/free_movie.dart';
import '../screens/free_movie_detail_screen.dart';

const String _channelId = 'movie_recommendations';
const String _channelName = 'New & Trending Movies';
const String _channelDesc = 'Random alerts for new & trending movies';
const String _taskName = 'streamverse_movie_notif';
const String _taskUnique = 'streamverse_movie_notif_task';
const String _prefNotified = 'notified_movie_ids'; // {id: epochMs}
const String _prefCache = 'cached_movies'; // JSON list

final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
bool _pluginReady = false;

Future<void> _initPlugin() async {
  if (_pluginReady) return;
  const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
  const initSettings = InitializationSettings(android: androidInit);
  await _plugin.initialize(
    initSettings,
    onDidReceiveNotificationResponse: _onTap,
    onDidReceiveBackgroundNotificationResponse: _onTap,
  );
  await _plugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(const AndroidNotificationChannel(
        _channelId, _channelName,
        description: _channelDesc,
        importance: Importance.max,
      ));
  _pluginReady = true;
}

/// Strip raw URLs / IMDb links and collapse to one clean line.
String _cleanSynopsis(String? s) {
  if (s == null || s.isEmpty) return '';
  var t = s
      .replaceAll(RegExp(r'https?:\/\/\S+', caseSensitive: false), '')
      .replaceAll(RegExp(r'\b(imdb|www)\.\S+', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (t.length > 160) t = '${t.substring(0, 157).trim()}…';
  return t;
}

String _movieId(FreeMovie m) => m.archiveId ?? m.directMp4 ?? '${m.title}|${m.year}';

String _encode(FreeMovie m) => jsonEncode({
      'title': m.title,
      'year': m.year,
      'genre': m.genre,
      'category': m.category,
      'poster': m.poster,
      'description': m.description,
      'directMp4': m.directMp4,
      'archiveId': m.archiveId,
      'archiveFile': m.archiveFile,
    });

FreeMovie? _decode(String? payload) {
  if (payload == null || payload.isEmpty) return null;
  try {
    final m = jsonDecode(payload) as Map<String, dynamic>;
    if ((m['title'] ?? '').toString().isEmpty) return null;
    return FreeMovie(
      title: (m['title'] ?? '').toString(),
      year: (m['year'] ?? '').toString(),
      genre: (m['genre'] ?? '').toString(),
      category: (m['category'] ?? 'Movies').toString(),
      poster: (m['poster'] ?? '').toString(),
      description: m['description'] as String?,
      directMp4: m['directMp4'] as String?,
      archiveId: m['archiveId'] as String?,
      archiveFile: m['archiveFile'] as String?,
    );
  } catch (_) {
    return null;
  }
}

@pragma('vm:entry-point')
void _onTap(NotificationResponse resp) {
  final movie = _decode(resp.payload);
  if (movie == null) return;
  // Defer until the navigator is available (cold start).
  void go() {
    final nav = appNavigatorKey.currentState;
    if (nav == null) {
      Future.delayed(const Duration(milliseconds: 400), go);
      return;
    }
    nav.push(MaterialPageRoute(builder: (_) => FreeMovieDetailScreen(movie: movie)));
  }
  go();
}

/// WorkManager background entry point (runs even when the app is killed).
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      await _showRandomMovieNotification();
    } catch (_) {}
    try {
      await _scheduleNext();
    } catch (_) {}
    return true;
  });
}

Future<List<FreeMovie>> _loadMovies() async {
  final prefs = await SharedPreferences.getInstance();
  try {
    final list = await FreeMoviesCatalog().fetch(page: Random().nextInt(5) + 1, rows: 40);
    final withPoster = list.where((m) => m.poster.isNotEmpty).toList();
    if (withPoster.isNotEmpty) {
      await prefs.setString(_prefCache, jsonEncode(withPoster.map((m) => jsonDecode(_encode(m))).toList()));
      return withPoster;
    }
  } catch (_) {}
  // Offline fallback: cached list.
  try {
    final raw = prefs.getString(_prefCache);
    if (raw != null) {
      final arr = jsonDecode(raw) as List;
      return arr.map((e) => _decode(jsonEncode(e))).whereType<FreeMovie>().toList();
    }
  } catch (_) {}
  return const [];
}

Future<void> _showRandomMovieNotification() async {
  await _initPlugin();
  final prefs = await SharedPreferences.getInstance();

  final movies = await _loadMovies();
  if (movies.isEmpty) return;

  // Prune the notified map to the last 7 days.
  final now = DateTime.now().millisecondsSinceEpoch;
  const sevenDays = 7 * 24 * 60 * 60 * 1000;
  Map<String, dynamic> notified = {};
  try {
    notified = jsonDecode(prefs.getString(_prefNotified) ?? '{}') as Map<String, dynamic>;
  } catch (_) {}
  notified.removeWhere((k, v) => (now - (v as num).toInt()) > sevenDays);

  var pool = movies.where((m) => !notified.containsKey(_movieId(m))).toList();
  if (pool.isEmpty) pool = movies; // everything seen recently — allow repeats

  final movie = pool[Random().nextInt(pool.length)];

  // Poster bytes for the rich BigPicture notification (native http, no CORS).
  ByteArrayAndroidBitmap? big;
  try {
    final res = await http.get(Uri.parse(movie.poster)).timeout(const Duration(seconds: 15));
    if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
      big = ByteArrayAndroidBitmap(res.bodyBytes);
    }
  } catch (_) {}

  final trending = Random().nextBool();
  final title = trending
      ? '🔥 Trending Now: ${movie.title} (${movie.year})'
      : '🎬 Just Added: ${movie.title}';
  final syn = _cleanSynopsis(movie.description);
  final body = (syn.isEmpty ? 'Watch in HD' : '$syn  •  Watch in HD');

  final androidDetails = AndroidNotificationDetails(
    _channelId, _channelName,
    channelDescription: _channelDesc,
    importance: Importance.max,
    priority: Priority.high,
    styleInformation: big != null
        ? BigPictureStyleInformation(big,
            largeIcon: big, contentTitle: title, summaryText: body, hideExpandedLargeIcon: false)
        : BigTextStyleInformation(body, contentTitle: title),
  );

  await _plugin.show(
    DateTime.now().millisecondsSinceEpoch ~/ 1000 % 100000,
    title,
    body,
    NotificationDetails(android: androidDetails),
    payload: _encode(movie),
  );

  notified[_movieId(movie)] = now;
  await prefs.setString(_prefNotified, jsonEncode(notified));
}

/// Schedule the next one-off task: random 6–16h, skipping 23:00–08:00 quiet hours.
Future<void> _scheduleNext() async {
  final rnd = Random();
  final hours = 6 + rnd.nextInt(11); // 6..16
  var target = DateTime.now().add(Duration(hours: hours, minutes: rnd.nextInt(60)));
  final h = target.hour;
  if (h >= 23 || h < 8) {
    // Move into the morning (08:00–10:00) of the appropriate day.
    final nextDay = h >= 23 ? target.add(const Duration(days: 1)) : target;
    target = DateTime(nextDay.year, nextDay.month, nextDay.day, 8 + rnd.nextInt(2), rnd.nextInt(60));
  }
  var delay = target.difference(DateTime.now());
  if (delay.isNegative) delay = const Duration(hours: 8);

  await Workmanager().registerOneOffTask(
    _taskUnique,
    _taskName,
    initialDelay: delay,
    existingWorkPolicy: ExistingWorkPolicy.replace,
    constraints: Constraints(networkType: NetworkType.connected),
  );
}

class NotificationService {
  static final NotificationService instance = NotificationService._();
  NotificationService._();
  factory NotificationService() => instance;

  Future<bool> _enabled() async {
    try {
      final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return (await a?.areNotificationsEnabled()) ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Startup: init, auto-request permission, register WorkManager, and either
  /// (re)schedule or pause based solely on the OS notification permission.
  Future<void> bootstrap() async {
    try {
      await _initPlugin();
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      await Workmanager().initialize(callbackDispatcher, isInDebugMode: false);
      if (await _enabled()) {
        await _scheduleNext(); // resumes automatically when re-enabled
      } else {
        await Workmanager().cancelByUniqueName(_taskUnique); // paused in OS settings
      }
    } catch (_) {}
  }

  /// Cold-start deep link: if the app was launched by tapping a notification.
  Future<void> handleLaunch() async {
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp ?? false) {
        final resp = details!.notificationResponse;
        if (resp != null) _onTap(resp);
      }
    } catch (_) {}
  }

  /// System-tray notification when a download finishes.
  Future<void> showDownloadComplete(String title) async {
    try {
      await _initPlugin();
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(const AndroidNotificationChannel(
            'downloads', 'Downloads',
            description: 'Download completion alerts',
            importance: Importance.high,
          ));
      const details = AndroidNotificationDetails(
        'downloads', 'Downloads',
        channelDescription: 'Download completion alerts',
        importance: Importance.high,
        priority: Priority.high,
      );
      await _plugin.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000 % 100000,
        '✅ Download complete',
        '$title — ready to watch offline',
        const NotificationDetails(android: details),
      );
    } catch (_) {}
  }

  /// Test helper — fires a real random movie notification after 5 seconds.
  Future<void> triggerTestMovieNotification() async {
    await _initPlugin();
    Future.delayed(const Duration(seconds: 5), () async {
      try {
        await _showRandomMovieNotification();
      } catch (_) {}
    });
  }
}
