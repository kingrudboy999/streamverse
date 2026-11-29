import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A movie the owner has uploaded to their Supabase-backed library.
class LibraryMovie {
  final String id;
  final String title;
  final String? description;
  final String? genre;
  final int? year;
  final String? posterUrl;
  final String? videoUrl;
  final String? quality;
  final bool isSeries;

  const LibraryMovie({
    required this.id,
    required this.title,
    this.description,
    this.genre,
    this.year,
    this.posterUrl,
    this.videoUrl,
    this.quality,
    this.isSeries = false,
  });

  factory LibraryMovie.fromRow(Map<String, dynamic> r) {
    final rawYear = r['year'];
    return LibraryMovie(
      id: r['id'].toString(),
      title: (r['title'] ?? 'Untitled').toString(),
      description: r['description']?.toString(),
      genre: r['genre']?.toString(),
      year: rawYear is int ? rawYear : int.tryParse(rawYear?.toString() ?? ''),
      posterUrl: r['poster_url']?.toString(),
      videoUrl: r['video_url']?.toString(),
      quality: r['quality']?.toString(),
      isSeries: r['is_series'] == true,
    );
  }
}

/// A single episode of a series in the owner's library.
class LibraryEpisode {
  final String id;
  final int season;
  final int episode;
  final String? title;
  final String? videoUrl;

  const LibraryEpisode({
    required this.id,
    required this.season,
    required this.episode,
    this.title,
    this.videoUrl,
  });

  factory LibraryEpisode.fromRow(Map<String, dynamic> r) {
    int asInt(dynamic v, int fallback) =>
        v is int ? v : int.tryParse(v?.toString() ?? '') ?? fallback;
    return LibraryEpisode(
      id: r['id'].toString(),
      season: asInt(r['season'], 1),
      episode: asInt(r['episode'], 1),
      title: r['title']?.toString(),
      videoUrl: r['video_url']?.toString(),
    );
  }

  String get label => (title == null || title!.isEmpty) ? 'Episode $episode' : title!;
}

/// Reads/writes the owner's movie library (Supabase Postgres + Storage).
class LibraryService {
  SupabaseClient get _sb => Supabase.instance.client;

  Future<List<LibraryMovie>> list() async {
    final rows = await _sb
        .from('movies')
        .select()
        .order('created_at', ascending: false);
    return (rows as List)
        .map((r) => LibraryMovie.fromRow(r as Map<String, dynamic>))
        .toList();
  }

  // --- Auth (owner/admin) ---
  bool get isSignedIn => _sb.auth.currentUser != null;
  String? get email => _sb.auth.currentUser?.email;

  Future<void> signIn(String email, String password) =>
      _sb.auth.signInWithPassword(email: email, password: password);

  Future<void> signUp(String email, String password) =>
      _sb.auth.signUp(email: email, password: password);

  Future<void> signOut() => _sb.auth.signOut();

  // --- Upload ---
  Future<String> uploadBytes(String path, Uint8List bytes, String contentType) async {
    await _sb.storage.from('media').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    return _sb.storage.from('media').getPublicUrl(path);
  }

  Future<void> addMovie({
    required String title,
    String? description,
    int? year,
    String? genre,
    required String posterUrl,
    required String videoUrl,
    String quality = '1080p',
  }) async {
    await _sb.from('movies').insert({
      'title': title,
      'description': description,
      'year': year,
      'genre': genre,
      'poster_url': posterUrl,
      'video_url': videoUrl,
      'quality': quality,
      'is_series': false,
    });
  }

  /// Creates a series shell (no single video) and returns its id.
  Future<String> addSeries({
    required String title,
    String? description,
    int? year,
    String? genre,
    String? posterUrl,
  }) async {
    final row = await _sb
        .from('movies')
        .insert({
          'title': title,
          'description': description,
          'year': year,
          'genre': genre,
          'poster_url': posterUrl,
          'is_series': true,
        })
        .select('id')
        .single();
    return row['id'].toString();
  }

  Future<void> addEpisode({
    required String movieId,
    required int season,
    required int episode,
    String? title,
    required String videoUrl,
  }) async {
    await _sb.from('episodes').insert({
      'movie_id': movieId,
      'season': season,
      'episode': episode,
      'title': title,
      'video_url': videoUrl,
    });
  }

  Future<void> updateMovie(String id,
      {String? title, int? year, String? genre, String? description}) async {
    final patch = <String, dynamic>{};
    if (title != null) patch['title'] = title;
    if (year != null) patch['year'] = year;
    if (genre != null) patch['genre'] = genre;
    if (description != null) patch['description'] = description;
    if (patch.isEmpty) return;
    await _sb.from('movies').update(patch).eq('id', id);
  }

  Future<void> deleteMovie(String id) async {
    await _sb.from('episodes').delete().eq('movie_id', id);
    await _sb.from('movies').delete().eq('id', id);
  }

  Future<void> deleteEpisode(String id) async {
    await _sb.from('episodes').delete().eq('id', id);
  }

  Future<List<LibraryEpisode>> listEpisodes(String movieId) async {
    final rows = await _sb
        .from('episodes')
        .select()
        .eq('movie_id', movieId)
        .order('season')
        .order('episode');
    return (rows as List)
        .map((r) => LibraryEpisode.fromRow(r as Map<String, dynamic>))
        .toList();
  }
}
