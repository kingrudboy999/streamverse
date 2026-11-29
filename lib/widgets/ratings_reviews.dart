import 'package:flutter/material.dart';

import '../personalization.dart';
import '../theme.dart';

/// Ratings + reviews + "Not interested" for any title. Public read; writing
/// requires sign-in. Backed by Supabase (ratings/reviews tables).
class RatingsReviews extends StatefulWidget {
  final MediaRef ref;
  const RatingsReviews({super.key, required this.ref});

  @override
  State<RatingsReviews> createState() => _RatingsReviewsState();
}

class _RatingsReviewsState extends State<RatingsReviews> {
  final _social = SocialService();
  final _personal = PersonalizationService();
  final _reviewCtrl = TextEditingController();

  RatingSummary _summary = const RatingSummary(0, 0);
  int? _myStars;
  List<Review> _reviews = const [];
  bool _notInterested = false;
  bool _spoilerOnPost = false;
  bool _loading = true;
  bool _posting = false;
  final Set<String> _revealed = {};

  String get _refId => widget.ref.refId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reviewCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        _social.ratingSummary(_refId),
        _social.myRating(_refId),
        _social.reviews(_refId),
        _personal.isSignedIn
            ? _personal.contains(kNotInterested, _refId)
            : Future.value(false),
      ]);
      if (!mounted) return;
      setState(() {
        _summary = results[0] as RatingSummary;
        _myStars = results[1] as int?;
        _reviews = results[2] as List<Review>;
        _notInterested = results[3] as bool;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  bool get _signedIn => _personal.isSignedIn;

  Future<void> _rate(int stars) async {
    if (!_signedIn) return _snack('Sign in to rate.');
    final newStars = _myStars == stars ? 0 : stars; // tap same star to clear-ish
    setState(() => _myStars = stars);
    try {
      await _social.rate(_refId, stars);
      final s = await _social.ratingSummary(_refId);
      if (mounted) setState(() => _summary = s);
    } catch (e) {
      _snack('$e');
    }
    // (kept simple: re-rating overwrites; no delete endpoint used)
    if (newStars == 0) {} // placeholder to avoid unused warning
  }

  Future<void> _toggleNotInterested() async {
    if (!_signedIn) return _snack('Sign in to manage recommendations.');
    try {
      final now = await _personal.toggle(kNotInterested, widget.ref);
      setState(() => _notInterested = now);
      _snack(now
          ? "We'll show less like this."
          : 'Removed from "Not interested".');
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _post() async {
    final body = _reviewCtrl.text.trim();
    if (body.isEmpty) return;
    if (!_signedIn) return _snack('Sign in to review.');
    setState(() => _posting = true);
    try {
      await _social.addReview(_refId, body, spoiler: _spoilerOnPost);
      _reviewCtrl.clear();
      _spoilerOnPost = false;
      final list = await _social.reviews(_refId);
      if (mounted) setState(() => _reviews = list);
    } catch (e) {
      _snack('$e');
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  Future<void> _delete(Review r) async {
    try {
      await _social.deleteReview(r.id);
      setState(() => _reviews = _reviews.where((x) => x.id != r.id).toList());
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _report(Review r) async {
    try {
      await _social.reportReview(r.id, 'reported by user');
      _snack('Thanks — the review was reported.');
    } catch (e) {
      _snack('$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: SizedBox(
            width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: kAccent))),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('Ratings & Reviews',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
            const Spacer(),
            TextButton.icon(
              onPressed: _toggleNotInterested,
              icon: Icon(_notInterested ? Icons.thumb_down_alt : Icons.thumb_down_off_alt,
                  size: 18, color: _notInterested ? kAccent : kMuted),
              label: Text('Not interested',
                  style: TextStyle(color: _notInterested ? kAccent : kMuted, fontSize: 12.5)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(children: [
          const Icon(Icons.star, color: Colors.amber, size: 20),
          const SizedBox(width: 6),
          Text(
            _summary.count == 0
                ? 'No ratings yet'
                : '${_summary.average.toStringAsFixed(1)} · ${_summary.count} rating${_summary.count == 1 ? '' : 's'}',
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
        ]),
        const SizedBox(height: 10),
        Row(
          children: [
            const Text('Your rating: ', style: TextStyle(color: kMuted, fontSize: 13)),
            for (var i = 1; i <= 5; i++)
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 1),
                constraints: const BoxConstraints(),
                onPressed: () => _rate(i),
                icon: Icon(
                  (_myStars ?? 0) >= i ? Icons.star : Icons.star_border,
                  color: kAccent,
                  size: 26,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_signedIn) ...[
          TextField(
            controller: _reviewCtrl,
            minLines: 1,
            maxLines: 4,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Write a review…',
              filled: true,
              fillColor: kSurfaceAlt,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          Row(
            children: [
              StatefulBuilder(
                builder: (_, setLocal) => Row(children: [
                  Checkbox(
                    value: _spoilerOnPost,
                    activeColor: kAccent,
                    onChanged: (v) => setState(() => _spoilerOnPost = v ?? false),
                  ),
                  const Text('Spoiler', style: TextStyle(color: kMuted, fontSize: 12.5)),
                ]),
              ),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: kAccent),
                onPressed: _posting ? null : _post,
                child: _posting
                    ? const SizedBox(
                        width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Post'),
              ),
            ],
          ),
        ] else
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Text('Sign in to rate and review.',
                style: TextStyle(color: kMuted, fontSize: 12.5)),
          ),
        const SizedBox(height: 10),
        if (_reviews.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('No reviews yet — be the first.',
                style: TextStyle(color: kMuted, fontSize: 13)),
          )
        else
          ..._reviews.map(_reviewTile),
      ],
    );
  }

  Widget _reviewTile(Review r) {
    final revealed = _revealed.contains(r.id) || !r.spoiler;
    final mine = _social.isMine(r);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: kAccentSoft,
                child: Text(
                  ((r.author ?? 'U').isNotEmpty ? (r.author ?? 'U')[0] : 'U')
                      .toUpperCase(),
                  style: const TextStyle(fontSize: 11, color: Colors.white),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(r.author ?? 'User',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
              ),
              if (r.spoiler)
                const Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Icon(Icons.visibility_off, size: 14, color: kMuted),
                ),
              PopupMenuButton<String>(
                color: kSurfaceAlt,
                icon: const Icon(Icons.more_horiz, size: 18, color: kMuted),
                onSelected: (v) => v == 'delete' ? _delete(r) : _report(r),
                itemBuilder: (_) => [
                  if (mine)
                    const PopupMenuItem(value: 'delete', child: Text('Delete'))
                  else
                    const PopupMenuItem(value: 'report', child: Text('Report')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (revealed)
            Text(r.body, style: const TextStyle(color: Color(0xFFCFCFD6), fontSize: 13.5, height: 1.4))
          else
            GestureDetector(
              onTap: () => setState(() => _revealed.add(r.id)),
              child: Row(children: const [
                Icon(Icons.warning_amber, size: 15, color: kAccent2),
                SizedBox(width: 6),
                Text('Spoiler — tap to reveal',
                    style: TextStyle(color: kAccent2, fontSize: 13)),
              ]),
            ),
        ],
      ),
    );
  }
}
