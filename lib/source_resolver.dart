import 'library.dart';
import 'services/archive_service.dart';
import 'wikimedia.dart';

/// A verified, playable/downloadable source for a title or episode, found by
/// searching our legal providers (Internet Archive, Wikimedia Commons, the
/// owner's Supabase library). Never fabricated — every entry points at a file
/// the provider's own metadata confirms exists.
class ResolvedSource {
  final String provider;
  final String label;
  final String playUrl;
  final String downloadUrl;
  final String? quality;
  final int? sizeBytes;
  final String? license;

  const ResolvedSource({
    required this.provider,
    required this.label,
    required this.playUrl,
    required this.downloadUrl,
    this.quality,
    this.sizeBytes,
    this.license,
  });

  String get sizeLabel {
    final b = sizeBytes;
    if (b == null || b <= 0) return '';
    const u = ['B', 'KB', 'MB', 'GB'];
    double s = b.toDouble();
    int i = 0;
    while (s >= 1024 && i < u.length - 1) { s /= 1024; i++; }
    return '${s.toStringAsFixed(s >= 10 || i == 0 ? 0 : 1)} ${u[i]}';
  }
}

class SourceResolver {
  final _archive = ArchiveService();
  final _wiki = WikimediaService();
  final _library = LibraryService();

  String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  bool _titlesRelate(String a, String b) {
    final na = _norm(a), nb = _norm(b);
    if (na.isEmpty || nb.isEmpty) return false;
    return na.contains(nb) || nb.contains(na);
  }

  List<ResolvedSource> _dedupe(List<ResolvedSource> list) {
    final seen = <String>{};
    final out = <ResolvedSource>[];
    for (final s in list) {
      if (seen.add(s.playUrl)) out.add(s);
    }
    out.sort((a, b) => (b.sizeBytes ?? 0).compareTo(a.sizeBytes ?? 0));
    return out;
  }

  /// Find legal sources for a specific episode. Matches conservatively: an
  /// archive item must relate to the show AND contain the exact SxxExx file.
  Future<List<ResolvedSource>> resolveEpisode(String show, int season, int episode) async {
    final results = <ResolvedSource>[];
    await Future.wait([
      _archiveEpisode(show, season, episode, results),
      _libraryEpisode(show, season, episode, results),
    ]);
    return _dedupe(results);
  }

  /// Find legal sources for a movie/show as a whole.
  Future<List<ResolvedSource>> resolveTitle(String title, {int? year}) async {
    final results = <ResolvedSource>[];
    await Future.wait([
      _archiveTitle(title, year, results),
      _wikiTitle(title, results),
      _libraryTitle(title, results),
    ]);
    return _dedupe(results);
  }

  Future<void> _archiveEpisode(String show, int season, int episode, List<ResolvedSource> out) async {
    try {
      final items = await _archive.search(show, rows: 6);
      for (final it in items.take(4)) {
        if (!_titlesRelate(it.title, show)) continue;
        final detail = await _archive.getDetail(it.identifier);
        for (final v in detail.videos) {
          if (v.season == season && v.episode == episode) {
            out.add(ResolvedSource(
              provider: 'Internet Archive',
              label: 'S$season·E$episode — ${it.title}',
              playUrl: v.url,
              downloadUrl: v.downloadUrl,
              quality: v.qualityLabel,
              sizeBytes: v.sizeBytes,
            ));
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _libraryEpisode(String show, int season, int episode, List<ResolvedSource> out) async {
    try {
      final movies = await _library.list();
      for (final m in movies.where((m) => m.isSeries && _titlesRelate(m.title, show))) {
        final eps = await _library.listEpisodes(m.id);
        for (final e in eps.where(
            (e) => e.season == season && e.episode == episode && (e.videoUrl ?? '').isNotEmpty)) {
          out.add(ResolvedSource(
            provider: 'My Library',
            label: 'S$season·E$episode — ${m.title}',
            playUrl: e.videoUrl!,
            downloadUrl: e.videoUrl!,
            quality: 'Owned',
          ));
        }
      }
    } catch (_) {}
  }

  Future<void> _archiveTitle(String title, int? year, List<ResolvedSource> out) async {
    try {
      final q = year != null ? '$title $year' : title;
      final items = await _archive.search('$q AND mediatype:(movies)', rows: 6);
      for (final it in items.take(3)) {
        if (!_titlesRelate(it.title, title)) continue;
        final detail = await _archive.getDetail(it.identifier);
        if (detail.videos.isEmpty) continue;
        final v = detail.videos.first;
        out.add(ResolvedSource(
          provider: 'Internet Archive',
          label: it.title,
          playUrl: v.url,
          downloadUrl: v.downloadUrl,
          quality: v.qualityLabel,
          sizeBytes: v.sizeBytes,
        ));
      }
    } catch (_) {}
  }

  Future<void> _wikiTitle(String title, List<ResolvedSource> out) async {
    try {
      final vids = await _wiki.search(title, limit: 6);
      for (final v in vids.where((v) => _titlesRelate(v.title, title))) {
        out.add(ResolvedSource(
          provider: 'Wikimedia Commons',
          label: v.title,
          playUrl: v.url,
          downloadUrl: v.url,
          quality: v.qualityLabel,
          sizeBytes: v.sizeBytes,
          license: v.license,
        ));
      }
    } catch (_) {}
  }

  Future<void> _libraryTitle(String title, List<ResolvedSource> out) async {
    try {
      final movies = await _library.list();
      for (final m in movies.where(
          (m) => !m.isSeries && (m.videoUrl ?? '').isNotEmpty && _titlesRelate(m.title, title))) {
        out.add(ResolvedSource(
          provider: 'My Library',
          label: m.title,
          playUrl: m.videoUrl!,
          downloadUrl: m.videoUrl!,
          quality: m.quality ?? 'Owned',
        ));
      }
    } catch (_) {}
  }
}
