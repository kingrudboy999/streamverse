import 'package:supabase_flutter/supabase_flutter.dart';

/// A portable reference to any catalogue item (movie, TV show, Wikimedia video,
/// library title, current movie) so it can be saved to Watchlist / Favourites
/// and re-opened later.
class MediaRef {
  final String refId; // e.g. 'archive:sex_madness', 'tv:169', 'wiki:<url>'
  final String kind; // archive | tv | current | wiki | library
  final String title;
  final String? posterUrl;
  final Map<String, dynamic> payload;

  const MediaRef({
    required this.refId,
    required this.kind,
    required this.title,
    this.posterUrl,
    this.payload = const {},
  });

  factory MediaRef.fromRow(Map<String, dynamic> r) => MediaRef(
        refId: r['ref_id'].toString(),
        kind: (r['kind'] ?? '').toString(),
        title: (r['title'] ?? 'Untitled').toString(),
        posterUrl: r['poster_url']?.toString(),
        payload: (r['payload'] as Map?)?.cast<String, dynamic>() ?? const {},
      );
}

const String kWatchlist = 'watchlist';
const String kFavorite = 'favorite';

/// Accounts + Watchlist/Favourites, backed by Supabase (RLS-protected per user).
class PersonalizationService {
  SupabaseClient get _sb => Supabase.instance.client;

  bool get isSignedIn => _sb.auth.currentUser != null;
  String? get email => _sb.auth.currentUser?.email;
  String? get _uid => _sb.auth.currentUser?.id;

  Future<void> signIn(String email, String password) =>
      _sb.auth.signInWithPassword(email: email, password: password);
  Future<void> signUp(String email, String password) =>
      _sb.auth.signUp(email: email, password: password);
  Future<void> signOut() => _sb.auth.signOut();
  Future<void> resetPassword(String email) =>
      _sb.auth.resetPasswordForEmail(email);

  Future<bool> contains(String list, String refId) async {
    final uid = _uid;
    if (uid == null) return false;
    final row = await _sb
        .from('user_media')
        .select('id')
        .eq('user_id', uid)
        .eq('ref_id', refId)
        .eq('list', list)
        .maybeSingle();
    return row != null;
  }

  /// Adds or removes a ref from a list. Returns the new membership state.
  Future<bool> toggle(String list, MediaRef ref) async {
    final uid = _uid;
    if (uid == null) throw Exception('Sign in to save items.');
    final existing = await _sb
        .from('user_media')
        .select('id')
        .eq('user_id', uid)
        .eq('ref_id', ref.refId)
        .eq('list', list)
        .maybeSingle();
    if (existing != null) {
      await _sb.from('user_media').delete().eq('id', existing['id']);
      return false;
    }
    await _sb.from('user_media').insert({
      'user_id': uid,
      'ref_id': ref.refId,
      'list': list,
      'kind': ref.kind,
      'title': ref.title,
      'poster_url': ref.posterUrl,
      'payload': ref.payload,
    });
    return true;
  }

  Future<List<MediaRef>> listOf(String list) async {
    final uid = _uid;
    if (uid == null) return const [];
    final rows = await _sb
        .from('user_media')
        .select()
        .eq('user_id', uid)
        .eq('list', list)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((r) => MediaRef.fromRow(r as Map<String, dynamic>))
        .toList();
  }

  // ---- Playback progress / Continue Watching ----

  Future<void> saveProgress({
    required String refId,
    String? kind,
    String? title,
    String? posterUrl,
    required String playUrl,
    String? downloadUrl,
    required int position,
    required int duration,
  }) async {
    final uid = _uid;
    if (uid == null || position < 3) return;
    try {
      await _sb.from('playback_progress').upsert({
        'user_id': uid,
        'ref_id': refId,
        'kind': kind,
        'title': title,
        'poster_url': posterUrl,
        'play_url': playUrl,
        'download_url': downloadUrl,
        'position_seconds': position,
        'duration_seconds': duration,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id,ref_id');
    } catch (_) {}
  }

  Future<int?> progressSeconds(String refId) async {
    final uid = _uid;
    if (uid == null) return null;
    final row = await _sb
        .from('playback_progress')
        .select('position_seconds,duration_seconds')
        .eq('user_id', uid)
        .eq('ref_id', refId)
        .maybeSingle();
    if (row == null) return null;
    final pos = (row['position_seconds'] as num?)?.toInt() ?? 0;
    final dur = (row['duration_seconds'] as num?)?.toInt() ?? 0;
    if (dur > 0 && pos > dur - 20) return null; // basically finished
    return pos > 5 ? pos : null;
  }

  Future<List<ContinueItem>> continueWatching() async {
    final uid = _uid;
    if (uid == null) return const [];
    final rows = await _sb
        .from('playback_progress')
        .select()
        .eq('user_id', uid)
        .order('updated_at', ascending: false)
        .limit(20);
    return (rows as List)
        .map((r) => ContinueItem.fromRow(r as Map<String, dynamic>))
        .where((c) => c.position > 5 && (c.duration == 0 || c.position < c.duration - 20))
        .toList();
  }

  Future<void> clearProgress(String refId) async {
    final uid = _uid;
    if (uid == null) return;
    await _sb.from('playback_progress').delete().eq('user_id', uid).eq('ref_id', refId);
  }
}

class ContinueItem {
  final String refId;
  final String? kind;
  final String title;
  final String? posterUrl;
  final String playUrl;
  final String? downloadUrl;
  final int position;
  final int duration;

  const ContinueItem({
    required this.refId,
    required this.title,
    required this.playUrl,
    this.kind,
    this.posterUrl,
    this.downloadUrl,
    this.position = 0,
    this.duration = 0,
  });

  double get fraction => duration > 0 ? (position / duration).clamp(0.0, 1.0) : 0.0;

  factory ContinueItem.fromRow(Map<String, dynamic> r) => ContinueItem(
        refId: r['ref_id'].toString(),
        kind: r['kind']?.toString(),
        title: (r['title'] ?? 'Untitled').toString(),
        posterUrl: r['poster_url']?.toString(),
        playUrl: (r['play_url'] ?? '').toString(),
        downloadUrl: r['download_url']?.toString(),
        position: (r['position_seconds'] as num?)?.toInt() ?? 0,
        duration: (r['duration_seconds'] as num?)?.toInt() ?? 0,
      );
}
