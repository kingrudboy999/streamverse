import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import 'fb_auth_platform.dart';

/// The authenticated Google/Firebase user.
class FbUser {
  final String uid;
  final String name;
  final String email;
  final String photo;
  final String idToken;
  const FbUser({
    required this.uid,
    this.name = '',
    this.email = '',
    this.photo = '',
    this.idToken = '',
  });

  static FbUser? parse(String json) {
    if (json.isEmpty) return null;
    try {
      final m = jsonDecode(json) as Map<String, dynamic>;
      final uid = (m['uid'] ?? '').toString();
      if (uid.isEmpty) return null;
      return FbUser(
        uid: uid,
        name: (m['name'] ?? '').toString(),
        email: (m['email'] ?? '').toString(),
        photo: (m['photo'] ?? '').toString(),
        idToken: (m['idToken'] ?? '').toString(),
      );
    } catch (_) {
      return null;
    }
  }
}

class AuthError implements Exception {
  final String message;
  AuthError(this.message);
  @override
  String toString() => message;
}

/// Real Firebase Authentication (Google Sign-In) for StreamVerse.
///
/// Handles the Google popup, a persistent session (Firebase default LOCAL
/// persistence => survives refresh & works across devices), the Cloud Firestore
/// profile (written by the JS shim, keyed by uid so there are no duplicates),
/// and a best-effort bridge that also signs the same identity into Supabase via
/// `signInWithIdToken` so the existing Supabase-backed features (watchlist,
/// reviews, notifications…) work for Google users. The bridge is non-fatal: if
/// Supabase's Google provider isn't configured it's simply skipped.
class FirebaseAuthService {
  bool get supported => fbaSupported();

  /// Synchronously-known current user (populated after the first auth-state
  /// event). May be null briefly on cold start — use [waitForUser] then.
  FbUser? get currentUser => FbUser.parse(fbaCurrentUser());

  bool get isSignedIn => currentUser != null;

  /// Resolves once Firebase has restored any persisted session.
  Future<FbUser?> waitForUser() async => FbUser.parse(await fbaWaitForUser());

  /// Launches the real Google account chooser (popup; redirect fallback on
  /// PWAs / blocked popups). Returns the signed-in user, or null when a
  /// redirect is in progress (the page navigates to Google and returns).
  /// Throws [AuthError] with a user-friendly message on failure.
  Future<FbUser?> signInWithGoogle() async {
    if (!supported) {
      throw AuthError('Google sign-in is only available on the web build right now.');
    }
    final r = await fbaSignInGoogle();
    if (r == 'REDIRECT') return null; // finishing after redirect back to the app
    if (r.startsWith('ERR:')) throw AuthError(_friendly(r.substring(4)));
    final user = FbUser.parse(r);
    if (user == null) throw AuthError('Sign-in failed. Please try again.');
    await _bridgeToSupabase(user.idToken);
    return user;
  }

  Future<void> signOut() async {
    await fbaSignOut();
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {}
  }

  /// Ensure the Google identity also has a Supabase session, so the existing
  /// Supabase-backed features (watchlist, ratings, reviews, push prefs) work.
  ///
  /// A Firebase ID token's audience is the Firebase project (not a Google OAuth
  /// client ID), so Supabase's Google provider can't consume it directly. We
  /// instead POST the token to our `/api/supabase-link` serverless function,
  /// which verifies it server-side and returns credentials for a dedicated
  /// Supabase shadow account; we then open a real Supabase session with them.
  /// Entirely best-effort: on any failure Firebase auth still succeeds and the
  /// Supabase features simply stay off.
  Future<void> _bridgeToSupabase(String idToken) async {
    if (idToken.isEmpty) return;
    try {
      if (Supabase.instance.client.auth.currentSession != null) return;
    } catch (_) {}
    try {
      final uri = kIsWeb
          ? Uri.base.resolve('/api/supabase-link')
          : Uri.parse('$kApiOrigin/api/supabase-link');
      final res = await http
          .post(uri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'idToken': idToken}))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return;
      final m = jsonDecode(res.body) as Map<String, dynamic>;
      if (m['linked'] != true) return;
      final email = (m['email'] ?? '').toString();
      final password = (m['password'] ?? '').toString();
      if (email.isEmpty || password.isEmpty) return;
      await Supabase.instance.client.auth
          .signInWithPassword(email: email, password: password);
    } catch (_) {
      // Non-fatal — Firebase auth already succeeded.
    }
  }

  /// Re-establish the Supabase session for an already-signed-in Google user
  /// (e.g. on app relaunch when the Supabase session wasn't restored). Safe to
  /// call anytime; it no-ops when a Supabase session already exists or there's
  /// no fresh Firebase ID token available.
  Future<void> ensureSupabaseLinked() async {
    try {
      if (Supabase.instance.client.auth.currentSession != null) return;
    } catch (_) {}
    if (!supported) return;
    final user = await waitForUser();
    if (user == null || user.idToken.isEmpty) return;
    await _bridgeToSupabase(user.idToken);
  }

  String _friendly(String code) {
    switch (code) {
      case 'auth/operation-not-allowed':
        return 'Google sign-in isn\'t enabled yet. Enable Google in Firebase → Authentication → Sign-in method.';
      case 'auth/unauthorized-domain':
        return 'This site isn\'t an authorized domain. Add it in Firebase → Authentication → Settings → Authorized domains.';
      case 'auth/popup-closed-by-user':
      case 'auth/cancelled-popup-request':
        return 'Sign-in cancelled.';
      case 'auth/popup-blocked':
        return 'Your browser blocked the popup. Allow popups for this site and try again.';
      case 'auth/network-request-failed':
        return 'Network error — check your connection and try again.';
      case 'no-firebase':
        return 'Couldn\'t load Firebase. Please refresh and try again.';
      default:
        return 'Could not sign in: $code';
    }
  }
}
