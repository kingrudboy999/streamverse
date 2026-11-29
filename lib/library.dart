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

  const LibraryMovie({
    required this.id,
    required this.title,
    this.description,
    this.genre,
    this.year,
    this.posterUrl,
    this.videoUrl,
    this.quality,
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
    );
  }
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
    });
  }
}
