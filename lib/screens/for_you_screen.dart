import 'package:flutter/material.dart';

import '../free_movies/free_movie.dart';
import '../personalization.dart';
import '../recommendations.dart';
import '../theme.dart';
import 'free_movie_detail_screen.dart';
import 'free_movies_screen.dart';

/// Personalised "For You" — recommended picks + "Because you watched" rows.
class ForYouScreen extends StatefulWidget {
  const ForYouScreen({super.key});

  @override
  State<ForYouScreen> createState() => _ForYouScreenState();
}

class _ForYouScreenState extends State<ForYouScreen> {
  final _reco = RecommendationsService();
  final _personal = PersonalizationService();
  late Future<_RecoData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_RecoData> _load() async {
    final rows = await _reco.becauseYouWatched();
    final picks = await _reco.recommended();
    return _RecoData(rows, picks);
  }

  void _open(FreeMovie m) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => FreeMovieDetailScreen(movie: m)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kBackground,
        title: const Text('For You', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: FutureBuilder<_RecoData>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: kAccent));
          }
          final data = snap.data;
          if (data == null) {
            return const Center(child: Text('Could not load recommendations.', style: TextStyle(color: kMuted)));
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 30),
            children: [
              if (!_personal.isSignedIn)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: Text('Sign in and rate titles for sharper, personalised picks.',
                      style: TextStyle(color: kMuted, fontSize: 13)),
                ),
              for (final row in data.rows) _row(row.title, row.items),
              if (data.picks.isNotEmpty) _row('Recommended for you', data.picks),
              if (data.rows.isEmpty && data.picks.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: Text('Watch or favourite a few titles to get recommendations.',
                      textAlign: TextAlign.center, style: TextStyle(color: kMuted))),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _row(String title, List<FreeMovie> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
          child: Row(children: [
            const Icon(Icons.auto_awesome, color: kAccent, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
          ]),
        ),
        SizedBox(
          height: 234,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => SizedBox(
              width: 132,
              child: FreePosterCard(movie: items[i], onTap: () => _open(items[i])),
            ),
          ),
        ),
      ],
    );
  }
}

class _RecoData {
  final List<RecoRow> rows;
  final List<FreeMovie> picks;
  const _RecoData(this.rows, this.picks);
}
