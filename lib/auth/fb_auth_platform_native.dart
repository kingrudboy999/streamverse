import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

/// Native (Android) Firebase Auth + Google Sign-In.
///
/// Uses the native Google account chooser (Google Play services, via the
/// google_sign_in plugin) — NOT a WebView and NOT an external browser — then
/// exchanges the Google credential for a Firebase session. The Firestore
/// profile is written over REST with the user's Firebase ID token (so no extra
/// Firestore plugin is needed and the write respects the security rules:
/// request.auth.uid == uid).
const String _webClientId =
    '75693372592-su7k0aud2iude4rgl3hv7ht8kj2npmca.apps.googleusercontent.com';
const String _projectId = 'streamverse-dccdb';

final GoogleSignIn _gsi = GoogleSignIn(
  serverClientId: _webClientId,
  scopes: const ['email', 'profile'],
);

bool fbaSupported() => true;

String fbaCurrentUser() {
  final u = FirebaseAuth.instance.currentUser;
  return u == null ? '' : _userJson(u);
}

Future<String> fbaWaitForUser() async {
  final cur = FirebaseAuth.instance.currentUser;
  if (cur != null) return _userJsonWithToken(cur);
  final u = await FirebaseAuth.instance.authStateChanges().first;
  return u == null ? '' : _userJsonWithToken(u);
}

Future<String> fbaSignInGoogle() async {
  try {
    final account = await _gsi.signIn(); // native account chooser
    if (account == null) return 'ERR:auth/popup-closed-by-user'; // user cancelled
    final gAuth = await account.authentication;
    final credential = GoogleAuthProvider.credential(
      idToken: gAuth.idToken,
      accessToken: gAuth.accessToken,
    );
    final uc = await FirebaseAuth.instance.signInWithCredential(credential);
    final u = uc.user;
    if (u == null) return 'ERR:no-user';
    await _writeProfile(u);
    // Emit the *Firebase* ID token (verified by /api/supabase-link), not the
    // Google OAuth credential token.
    return _userJsonWithToken(u);
  } on FirebaseAuthException catch (e) {
    return 'ERR:auth/${e.code}';
  } catch (e) {
    return 'ERR:$e';
  }
}

Future<String> fbaSignOut() async {
  try {
    await _gsi.signOut();
  } catch (_) {}
  try {
    await FirebaseAuth.instance.signOut();
  } catch (_) {}
  return '';
}

String _userJson(User u) => jsonEncode({
      'uid': u.uid,
      'name': u.displayName ?? '',
      'email': u.email ?? '',
      'photo': u.photoURL ?? '',
    });

/// Same as [_userJson] but also includes the Firebase ID token.
Future<String> _userJsonWithToken(User u) async {
  String token = '';
  try {
    token = await u.getIdToken() ?? '';
  } catch (_) {}
  return jsonEncode({
    'uid': u.uid,
    'name': u.displayName ?? '',
    'email': u.email ?? '',
    'photo': u.photoURL ?? '',
    'idToken': token,
  });
}

/// Create/update the Firestore profile doc (id = uid) via REST, authorized by
/// the user's own Firebase ID token.
Future<void> _writeProfile(User u) async {
  try {
    final idToken = await u.getIdToken();
    if (idToken == null) return;
    final mask = ['uid', 'name', 'email', 'photo', 'provider', 'updatedAt']
        .map((f) => 'updateMask.fieldPaths=$f')
        .join('&');
    final url = Uri.parse(
      'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/users/${u.uid}?$mask',
    );
    final body = jsonEncode({
      'fields': {
        'uid': {'stringValue': u.uid},
        'name': {'stringValue': u.displayName ?? ''},
        'email': {'stringValue': u.email ?? ''},
        'photo': {'stringValue': u.photoURL ?? ''},
        'provider': {'stringValue': 'google'},
        'updatedAt': {'timestampValue': DateTime.now().toUtc().toIso8601String()},
      }
    });
    await http.patch(url,
        headers: {'Authorization': 'Bearer $idToken', 'Content-Type': 'application/json'},
        body: body);
  } catch (_) {}
}
