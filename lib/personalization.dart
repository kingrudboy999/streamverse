import 'package:supabase_flutter/supabase_flutter.dart';

import 'push.dart';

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
const String kNotInterested = 'not_interested';

/// A user review of a title.
class Review {
  final String id;
  final String userId;
  final String refId;
  final String? author;
  final String body;
  final bool spoiler;
  final DateTime? createdAt;

  const Review({
    required this.id,
    required this.userId,
    required this.refId,
    required this.body,
    this.author,
    this.spoiler = false,
    this.createdAt,
  });

  factory Review.fromRow(Map<String, dynamic> r) => Review(
        id: r['id'].toString(),
        userId: (r['user_id'] ?? '').toString(),
        refId: (r['ref_id'] ?? '').toString(),
        author: r['author']?.toString(),
        body: (r['body'] ?? '').toString(),
        spoiler: r['spoiler'] == true,
        createdAt: DateTime.tryParse(r['created_at']?.toString() ?? ''),
      );
}

class RatingSummary {
  final double average;
  final int count;
  const RatingSummary(this.average, this.count);
}

class AppNotification {
  final String id;
  final String title;
  final String? body;
  final String? kind;
  final bool read;
  final DateTime? createdAt;
  const AppNotification({
    required this.id,
    required this.title,
    this.body,
    this.kind,
    this.read = false,
    this.createdAt,
  });
  factory AppNotification.fromRow(Map<String, dynamic> r) => AppNotification(
        id: r['id'].toString(),
        title: (r['title'] ?? '').toString(),
        body: r['body']?.toString(),
        kind: r['kind']?.toString(),
        read: r['read'] == true,
        createdAt: DateTime.tryParse(r['created_at']?.toString() ?? ''),
      );
}

/// In-app notification centre (Supabase `notifications`, RLS per user).
class NotificationsService {
  SupabaseClient get _sb => Supabase.instance.client;
  String? get _uid => _sb.auth.currentUser?.id;
  bool get isSignedIn => _uid != null;

  Future<List<AppNotification>> list() async {
    final uid = _uid;
    if (uid == null) return const [];
    final rows = await _sb
        .from('notifications')
        .select()
        .eq('user_id', uid)
        .order('created_at', ascending: false)
        .limit(100);
    return (rows as List)
        .map((r) => AppNotification.fromRow(r as Map<String, dynamic>))
        .toList();
  }

  Future<int> unreadCount() async {
    final uid = _uid;
    if (uid == null) return 0;
    final rows = await _sb
        .from('notifications')
        .select('id')
        .eq('user_id', uid)
        .eq('read', false);
    return (rows as List).length;
  }

  Future<void> create(String title, {String? body, String? kind}) async {
    final uid = _uid;
    if (uid == null) return;
    try {
      await _sb.from('notifications').insert({
        'user_id': uid,
        'title': title,
        'body': body,
        'kind': kind,
      });
      // Also deliver as a real OS push to this user's registered devices.
      await PushService().notifySelf(title, body: body);
    } catch (_) {}
  }

  Future<void> markRead(String id) async {
    await _sb.from('notifications').update({'read': true}).eq('id', id);
  }

  Future<void> markAllRead() async {
    final uid = _uid;
    if (uid == null) return;
    await _sb.from('notifications').update({'read': true}).eq('user_id', uid).eq('read', false);
  }

  Future<void> clearAll() async {
    final uid = _uid;
    if (uid == null) return;
    await _sb.from('notifications').delete().eq('user_id', uid);
  }
}

/// Ratings, reviews & "not interested" feedback (Supabase, public-read / own-write).
class SocialService {
  SupabaseClient get _sb => Supabase.instance.client;
  String? get _uid => _sb.auth.currentUser?.id;
  bool get isSignedIn => _uid != null;
  String get _authorName =>
      _sb.auth.currentUser?.email?.split('@').first ?? 'User';

  Future<void> rate(String refId, int stars) async {
    final uid = _uid;
    if (uid == null) throw Exception('Sign in to rate.');
    await _sb.from('ratings').upsert({
      'user_id': uid,
      'ref_id': refId,
      'stars': stars,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id,ref_id');
  }

  Future<int?> myRating(String refId) async {
    final uid = _uid;
    if (uid == null) return null;
    final row = await _sb
        .from('ratings')
        .select('stars')
        .eq('user_id', uid)
        .eq('ref_id', refId)
        .maybeSingle();
    return (row?['stars'] as num?)?.toInt();
  }

  Future<RatingSummary> ratingSummary(String refId) async {
    final rows = await _sb.from('ratings').select('stars').eq('ref_id', refId);
    final list = rows as List;
    if (list.isEmpty) return const RatingSummary(0, 0);
    final total = list.fold<int>(0, (s, r) => s + ((r['stars'] as num?)?.toInt() ?? 0));
    return RatingSummary(total / list.length, list.length);
  }

  Future<List<Review>> reviews(String refId) async {
    final rows = await _sb
        .from('reviews')
        .select()
        .eq('ref_id', refId)
        .order('created_at', ascending: false)
        .limit(100);
    return (rows as List).map((r) => Review.fromRow(r as Map<String, dynamic>)).toList();
  }

  Future<void> addReview(String refId, String body, {bool spoiler = false}) async {
    final uid = _uid;
    if (uid == null) throw Exception('Sign in to review.');
    await _sb.from('reviews').insert({
      'user_id': uid,
      'ref_id': refId,
      'author': _authorName,
      'body': body,
      'spoiler': spoiler,
    });
  }

  Future<void> deleteReview(String id) async {
    await _sb.from('reviews').delete().eq('id', id);
  }

  Future<void> reportReview(String reviewId, String reason) async {
    final uid = _uid;
    if (uid == null) throw Exception('Sign in to report.');
    await _sb.from('review_reports').insert({
      'user_id': uid,
      'review_id': reviewId,
      'reason': reason,
    });
  }

  bool isMine(Review r) => r.userId == _uid;
}

/// A user-created collection (named list). Membership is stored in `user_media`
/// under the list key `col:<id>`, reusing the existing per-user RLS.
class Collection {
  final String id;
  final String name;
  const Collection({required this.id, required this.name});

  String get listKey => 'col:$id';

  factory Collection.fromRow(Map<String, dynamic> r) => Collection(
        id: r['id'].toString(),
        name: (r['name'] ?? 'Untitled').toString(),
      );
}

/// Custom Collections, backed by the `collections` table (RLS per user).
class CollectionsService {
  SupabaseClient get _sb => Supabase.instance.client;
  String? get _uid => _sb.auth.currentUser?.id;
  bool get isSignedIn => _uid != null;

  Future<List<Collection>> list() async {
    final uid = _uid;
    if (uid == null) return const [];
    final rows = await _sb
        .from('collections')
        .select()
        .eq('user_id', uid)
        .order('created_at', ascending: false);
    return (rows as List)
        .map((r) => Collection.fromRow(r as Map<String, dynamic>))
        .toList();
  }

  Future<Collection> create(String name) async {
    final uid = _uid;
    if (uid == null) throw Exception('Sign in to create collections.');
    final row = await _sb
        .from('collections')
        .insert({'user_id': uid, 'name': name})
        .select()
        .single();
    return Collection.fromRow(row);
  }

  Future<void> rename(String id, String name) async {
    await _sb.from('collections').update({'name': name}).eq('id', id);
  }

  Future<void> delete(String id) async {
    final uid = _uid;
    if (uid == null) return;
    await _sb.from('user_media').delete().eq('user_id', uid).eq('list', 'col:$id');
    await _sb.from('collections').delete().eq('id', id);
  }

  /// Count of items in a collection.
  Future<int> count(String id) async {
    final uid = _uid;
    if (uid == null) return 0;
    final rows = await _sb
        .from('user_media')
        .select('id')
        .eq('user_id', uid)
        .eq('list', 'col:$id');
    return (rows as List).length;
  }
}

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
