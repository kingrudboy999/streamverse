import 'free_movies/free_movie.dart';
import 'personalization.dart';

/// A titled recommendation row.
class RecoRow {
  final String title;
  final List<FreeMovie> items;
  const RecoRow(this.title, this.items);
}

/// Personalised recommendations derived from the user's own activity
/// (continue-watching, watchlist, favourites) and the free catalogue.
/// Respects "Not interested" feedback. No external AI/keys required.
class RecommendationsService {
  final _personal = PersonalizationService();
  final _catalog = FreeMoviesCatalog();

  Future<Set<String>> _excludedTitles() async {
    try {
      final list = await _personal.listOf(kNotInterested);
      return list.map((m) => m.title.toLowerCase()).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  /// "Because you watched X" rows from the user's recent activity.
  Future<List<RecoRow>> becauseYouWatched() async {
    if (!_personal.isSignedIn) return const [];
    final exclude = await _excludedTitles();
    final seeds = <MediaRef>[];
    try {
      final cw = await _personal.continueWatching();
      seeds.addAll(cw.map((c) => MediaRef(
          refId: c.refId, kind: c.kind ?? '', title: c.title, posterUrl: c.posterUrl)));
    } catch (_) {}
    try {
      seeds.addAll(await _personal.listOf(kFavorite));
    } catch (_) {}
    try {
      seeds.addAll(await _personal.listOf(kWatchlist));
    } catch (_) {}

    final seen = <String>{};
    final picks = <MediaRef>[];
    for (final s in seeds) {
      final t = s.title.toLowerCase().trim();
      if (t.isEmpty) continue;
      if (seen.add(t)) picks.add(s);
      if (picks.length >= 3) break;
    }

    final rows = <RecoRow>[];
    for (final s in picks) {
      try {
        final rel = await _catalog.searchArchive(s.title, rows: 12);
        final filtered = rel
            .where((m) =>
                m.title.toLowerCase() != s.title.toLowerCase() &&
                !exclude.contains(m.title.toLowerCase()))
            .take(12)
            .toList();
        if (filtered.length >= 3) {
          rows.add(RecoRow('Because you watched ${s.title}', filtered));
        }
      } catch (_) {}
    }
    return rows;
  }

  /// A general "Recommended for you" set (featured + popular), minus
  /// titles the user marked "Not interested".
  Future<List<FreeMovie>> recommended() async {
    final exclude = await _excludedTitles();
    final list = <FreeMovie>[
      ...FreeMoviesCatalog.featured,
      ...FreeMoviesCatalog.featuredAnime,
      ...FreeMoviesCatalog.featuredChinese,
      ...FreeMoviesCatalog.featuredKorean,
    ];
    try {
      list.addAll(await _catalog.fetch(rows: 24));
    } catch (_) {}
    final seen = <String>{};
    final out = <FreeMovie>[];
    for (final m in list) {
      final t = m.title.toLowerCase();
      if (m.poster.isEmpty || exclude.contains(t)) continue;
      if (seen.add(t)) out.add(m);
    }
    return out;
  }
}
