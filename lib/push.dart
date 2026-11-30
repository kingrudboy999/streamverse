import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth/firebase_auth_service.dart';
import 'config.dart';
import 'push/push_platform.dart';

/// Real push notifications for StreamVerse.
///
/// Web: registers a Firebase Cloud Messaging token (web/push.js +
/// firebase-messaging-sw.js), stores it per-user in Supabase
/// (`push_subscriptions`, RLS), and delivers OS-level notifications sent by the
/// `/api/push-send` serverless function (FCM HTTP v1, service account held
/// server-side). Native platforms are a no-op until their own FCM config
/// (google-services.json / APNs) is added.
class PushService {
  SupabaseClient get _sb => Supabase.instance.client;
  final FirebaseAuthService _fbAuth = FirebaseAuthService();

  /// Supabase session uid (null when signed in only via Google/Firebase).
  String? get _supaUid => _sb.auth.currentUser?.id;

  /// Owner id for this device's token — works whether the user signed in with
  /// email (Supabase) OR Google (Firebase). This is why "enable notifications"
  /// no longer says "sign in" for Google users.
  String? get _ownerUid => _supaUid ?? _fbAuth.currentUser?.uid;

  String? _lastToken;

  /// Whether this build/browser can register for web push (secure context,
  /// service workers, a VAPID key configured).
  bool get supported => pushSupported();

  /// Request permission, obtain a token and store it. Returns a user-facing
  /// result describing success or exactly why it couldn't enable.
  Future<PushResult> enable() async {
    if (_ownerUid == null) return const PushResult(false, 'Sign in first to enable notifications.');
    if (!supported) {
      return const PushResult(false,
          'Push notifications aren\'t available here (needs a supported browser over HTTPS, and a configured VAPID key).');
    }
    final t = await pushGetToken();
    if (t.isEmpty) {
      return const PushResult(false, 'Push notifications aren\'t available on this device/browser.');
    }
    if (t.startsWith('ERR:')) {
      final reason = t.substring(4);
      if (reason == 'no_vapid') {
        return const PushResult(false, 'Push isn\'t fully configured yet (missing Web Push VAPID key).');
      }
      if (reason == 'denied') {
        return const PushResult(false, 'Notification permission was blocked. Allow it in your browser settings.');
      }
      return PushResult(false, 'Couldn\'t enable notifications: $reason');
    }
    _lastToken = t;
    // Store in Supabase only when there is a Supabase session (RLS). Google /
    // Firebase users skip this and rely on the Firestore mirror below.
    if (_supaUid != null) {
      try {
        await _sb.from('push_subscriptions').upsert({
          'user_id': _supaUid,
          'token': t,
          'platform': kIsWeb ? 'web' : 'native',
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }, onConflict: 'user_id,token');
      } catch (_) {
        // non-fatal; the Firestore mirror below still lets broadcasts reach us
      }
    }
    // Mirror the token into Firestore (server-side) so admin broadcasts can
    // reach this device — works for both Supabase and Firebase identities.
    await _registerForBroadcast(t);
    return PushResult(true, 'Push notifications enabled on this device.', token: t);
  }

  Future<void> _registerForBroadcast(String token) async {
    final uid = _ownerUid;
    if (uid == null) return;
    try {
      final base = kIsWeb
          ? Uri.base.resolve('/api/register-token')
          : Uri.parse('$kApiOrigin/api/register-token');
      await http.post(base,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'uid': uid, 'token': token, 'platform': kIsWeb ? 'web' : 'native'}));
    } catch (_) {}
  }

  /// This user's registered device tokens (readable via RLS).
  Future<List<String>> myTokens() async {
    final uid = _supaUid;
    if (uid == null) return const [];
    try {
      final rows = await _sb.from('push_subscriptions').select('token').eq('user_id', uid);
      return (rows as List)
          .map((r) => (r['token'] ?? '').toString())
          .where((s) => s.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Best-effort OS push to the signed-in user's own devices. Used so that
  /// in-app notification events (e.g. "Download complete") also arrive as real
  /// push notifications. Silent on failure.
  Future<void> notifySelf(String title, {String? body, String? link}) async {
    try {
      final tokens = await myTokens();
      if (tokens.isEmpty) return;
      await _send(tokens, title, body: body, link: link);
    } catch (_) {}
  }

  /// Sends a real test push to this user's devices and reports the outcome.
  Future<String> sendTest() async {
    var tokens = await myTokens();
    // Google/Firebase users have no Supabase token row — fall back to the token
    // we just registered on this device.
    if (tokens.isEmpty && _lastToken != null) tokens = [_lastToken!];
    if (tokens.isEmpty) return 'Enable notifications on this device first.';
    final ok = await _send(tokens, 'StreamVerse',
        body: 'Your push notifications are working 🎉', link: '/');
    return ok
        ? 'Test notification sent — check your device.'
        : 'Couldn\'t send (the server sending key isn\'t configured yet).';
  }

  Future<bool> _send(List<String> tokens, String title, {String? body, String? link}) async {
    try {
      final base = kIsWeb
          ? Uri.base.resolve('/api/push-send')
          : Uri.parse('$kApiOrigin/api/push-send');
      final res = await http.post(
        base,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'tokens': tokens, 'title': title, 'body': body, 'link': link}),
      );
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}

class PushResult {
  final bool ok;
  final String message;
  final String? token;
  const PushResult(this.ok, this.message, {this.token});
}
