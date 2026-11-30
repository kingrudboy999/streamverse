import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';

/// A reported review surfaced in the moderation queue.
class ReportedReview {
  final String reportId;
  final String? reason;
  final String reviewId;
  final String? reviewBody;
  final String? author;
  final DateTime? reportedAt;
  const ReportedReview({
    required this.reportId,
    required this.reviewId,
    this.reason,
    this.reviewBody,
    this.author,
    this.reportedAt,
  });
}

class AdminStats {
  final int movies;
  final int reviews;
  final int ratings;
  final int reports;
  const AdminStats({this.movies = 0, this.reviews = 0, this.ratings = 0, this.reports = 0});
}

/// Admin role + moderation. Role is bootstrapped (first user claims it via the
/// `claim_admin` SECURITY DEFINER function); afterwards it's locked.
class AdminService {
  SupabaseClient get _sb => Supabase.instance.client;
  String? get _uid => _sb.auth.currentUser?.id;
  bool get isSignedIn => _uid != null;

  /// Send a real push broadcast to every registered device (admin only).
  /// Returns a human-readable delivery summary distinguishing targeted vs sent.
  Future<String> broadcast({
    required String title,
    String? body,
    String? link,
    String? image,
    String category = 'announcement',
  }) async {
    final token = _sb.auth.currentSession?.accessToken;
    if (token == null) return 'Sign in as an admin first.';
    final base = kIsWeb
        ? Uri.base.resolve('/api/push-broadcast')
        : Uri.parse('$kApiOrigin/api/push-broadcast');
    try {
      final res = await http.post(
        base,
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
        body: jsonEncode({
          'title': title,
          if (body != null) 'body': body,
          if (link != null) 'link': link,
          if (image != null) 'image': image,
          'category': category,
        }),
      );
      if (res.statusCode == 403) return 'Not authorized — admin only.';
      if (res.statusCode == 503) return 'Server not configured (missing service account).';
      if (res.statusCode != 200) return 'Broadcast failed (HTTP ${res.statusCode}).';
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      return 'Sent ${j['sent']} of ${j['targeted']} targeted '
          '(${j['accepted']} devices · failed ${j['failed']} · skipped ${j['skipped']} · cleaned ${j['cleaned']}).';
    } catch (e) {
      return 'Error: $e';
    }
  }

  Future<bool> isAdmin() async {
    final uid = _uid;
    if (uid == null) return false;
    try {
      final row =
          await _sb.from('admins').select('user_id').eq('user_id', uid).maybeSingle();
      return row != null;
    } catch (_) {
      return false;
    }
  }

  /// Returns true if this call made the current user the first admin.
  Future<bool> claimAdmin() async {
    try {
      final res = await _sb.rpc('claim_admin');
      return res == true;
    } catch (_) {
      return false;
    }
  }

  Future<AdminStats> stats() async {
    Future<int> count(String table) async {
      try {
        final rows = await _sb.from(table).select('id');
        return (rows as List).length;
      } catch (_) {
        return 0;
      }
    }

    final results = await Future.wait([
      count('movies'),
      count('reviews'),
      count('ratings').catchError((_) => 0),
      count('review_reports'),
    ]);
    // ratings has no 'id' column (composite PK) — count rows differently.
    int ratings = 0;
    try {
      final r = await _sb.from('ratings').select('ref_id');
      ratings = (r as List).length;
    } catch (_) {}
    return AdminStats(
      movies: results[0],
      reviews: results[1],
      ratings: ratings,
      reports: results[3],
    );
  }

  Future<List<ReportedReview>> reports() async {
    try {
      final rows = await _sb
          .from('review_reports')
          .select('id, reason, created_at, review_id, reviews(id, body, author)')
          .order('created_at', ascending: false);
      return (rows as List).map((raw) {
        final r = raw as Map<String, dynamic>;
        final rev = r['reviews'] as Map<String, dynamic>?;
        return ReportedReview(
          reportId: r['id'].toString(),
          reason: r['reason']?.toString(),
          reviewId: (r['review_id'] ?? rev?['id'] ?? '').toString(),
          reviewBody: rev?['body']?.toString(),
          author: rev?['author']?.toString(),
          reportedAt: DateTime.tryParse(r['created_at']?.toString() ?? ''),
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> deleteReview(String reviewId) async {
    await _sb.from('reviews').delete().eq('id', reviewId);
  }

  Future<void> dismissReport(String reportId) async {
    await _sb.from('review_reports').delete().eq('id', reportId);
  }
}
