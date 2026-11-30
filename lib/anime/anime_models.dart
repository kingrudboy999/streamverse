/// Unified anime data model shared across providers (AniList, Jikan, AnimeDoc,
/// Internet Archive). Each provider normalizes its response into [AnimeTitle]
/// so the UI and the aggregator can treat every source the same way.
library;

/// Which backend a title (or source) came from.
enum AnimeProvider { anilist, jikan, animedoc, archive }

class AnimeTitle {
  final AnimeProvider provider;

  /// Provider-native id (AniList id, MAL id, AnimeDoc subjectId, archive id).
  final String id;

  /// AnimeDoc only: the path used to look up details / media sources.
  final String? detailPath;

  final String title;
  final String? titleJapanese;
  final String? synopsis;
  final String? posterUrl;
  final String? bannerUrl;
  final double? score; // 0..10
  final int? year;
  final List<String> genres;
  final int? episodes;
  final String? studio;
  final String? status; // RELEASING / FINISHED / NOT_YET_RELEASED ...
  final String? format; // TV / MOVIE / OVA / ONA ...
  final String? trailerYoutubeId;

  /// True when this title can be resolved to a playable video right now
  /// (AnimeDoc playable titles, or a verified public-domain archive item).
  final bool maybePlayable;

  const AnimeTitle({
    required this.provider,
    required this.id,
    required this.title,
    this.detailPath,
    this.titleJapanese,
    this.synopsis,
    this.posterUrl,
    this.bannerUrl,
    this.score,
    this.year,
    this.genres = const [],
    this.episodes,
    this.studio,
    this.status,
    this.format,
    this.trailerYoutubeId,
    this.maybePlayable = false,
  });

  bool get isMovie => (format ?? '').toUpperCase() == 'MOVIE';

  /// Normalized key for cross-provider de-duplication.
  String get dedupeKey {
    final t = title
        .toLowerCase()
        .replaceAll(RegExp(r'\[[^\]]*\]'), '') // drop "[English]" etc.
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim();
    return year != null ? '$t|$year' : t;
  }
}

/// A single playable video variant (one resolution) for a title/episode.
class AnimeVideoSource {
  final AnimeProvider provider;
  final String url;
  final int? height; // 360 / 480 / 720 / 1080
  final String format; // MP4 / HLS ...
  final String? codec;
  final int? sizeBytes;

  /// Whether this source is safe to offer as an offline download. Only true for
  /// public-domain / openly-licensed material (Internet Archive). Aggregated
  /// third-party streams are stream-only.
  final bool downloadable;

  const AnimeVideoSource({
    required this.provider,
    required this.url,
    this.height,
    this.format = 'MP4',
    this.codec,
    this.sizeBytes,
    this.downloadable = false,
  });

  String get label => height != null ? '${height}p' : format;
}

class AnimeSubtitle {
  final String url;
  final String language; // "English"
  final String code; // "en"
  const AnimeSubtitle({required this.url, required this.language, this.code = ''});
}

/// Resolved, ready-to-play bundle for one episode/movie.
class AnimePlayback {
  final List<AnimeVideoSource> sources; // highest quality first
  final List<AnimeSubtitle> subtitles;
  const AnimePlayback({this.sources = const [], this.subtitles = const []});

  bool get isEmpty => sources.isEmpty;
  AnimeVideoSource? get best => sources.isEmpty ? null : sources.first;
}

/// De-duplicate a merged list of titles, keeping the first occurrence of each
/// normalized key (callers should pass richer providers first).
List<AnimeTitle> dedupeTitles(Iterable<AnimeTitle> input) {
  final seen = <String>{};
  final out = <AnimeTitle>[];
  for (final t in input) {
    if (t.title.trim().isEmpty) continue;
    if (seen.add(t.dedupeKey)) out.add(t);
  }
  return out;
}
