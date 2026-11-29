import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../downloads/download_actions.dart';
import '../models/title_detail.dart';
import '../share.dart';
import '../models/title_item.dart';
import '../models/video_file.dart';
import '../personalization.dart';
import '../services/archive_service.dart';
import '../theme.dart';
import '../widgets/ken_burns.dart';
import '../widgets/personalization_widgets.dart';
import '../widgets/ratings_reviews.dart';
import 'player_screen.dart';

/// Title page: artwork, synopsis, and a play/download list that adapts to
/// movies, multi-part films, or full series with seasons & episodes.
class DetailScreen extends StatefulWidget {
  final String identifier;
  final TitleItem? preview;

  const DetailScreen({super.key, required this.identifier, this.preview});

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  final _service = ArchiveService();
  late Future<TitleDetail> _future;
  int _selectedSeason = 1;

  @override
  void initState() {
    super.initState();
    _future = _service.getDetail(widget.identifier);
  }

  void _play(VideoFile file, String title, {String? poster}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          url: file.url,
          title: title,
          downloadLink: file.downloadUrl,
          track: true,
          trackKind: 'archive',
          trackPoster: poster,
        ),
      ),
    );
  }

  Future<void> _download(VideoFile file) async {
    await startDownload(context, file.downloadUrl, file.name);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<TitleDetail>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _loadingScaffold();
          }
          if (snapshot.hasError) {
            return _errorScaffold('${snapshot.error}');
          }
          final detail = snapshot.data!;
          return _content(detail);
        },
      ),
    );
  }

  Widget _content(TitleDetail detail) {
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          expandedHeight: 300,
          pinned: true,
          backgroundColor: kBackground,
          actions: [
            IconButton(
              tooltip: 'Share',
              icon: const Icon(Icons.share_outlined),
              onPressed: () => shareLink(context,
                  title: widget.preview?.title ?? 'StreamVerse',
                  archiveId: widget.identifier),
            ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(
              fit: StackFit.expand,
              children: [
                KenBurnsImage(url: detail.backdropUrl),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, kBackground],
                      stops: [0.45, 1.0],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(child: _info(detail)),
      ],
    );
  }

  Widget _info(TitleDetail detail) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  detail.title,
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
              ),
              SaveButtons(
                refBuilder: () => MediaRef(
                  refId: 'archive:${detail.identifier}',
                  kind: 'archive',
                  title: detail.title,
                  posterUrl: detail.backdropUrl,
                  payload: {'identifier': detail.identifier},
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (detail.year != null)
                _chip(detail.year!),
              if (detail.creator != null)
                Expanded(
                  child: Text(
                    detail.creator!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: kMuted, fontSize: 13),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (!detail.hasVideos)
            _noPlayback()
          else
            _primaryAction(detail),
          if (detail.description != null) ...[
            const SizedBox(height: 18),
            Text(
              detail.description!,
              style: const TextStyle(color: Color(0xFFCFCFD6), height: 1.45, fontSize: 14),
            ),
          ],
          const SizedBox(height: 22),
          if (detail.videos.length > 1) _episodeSection(detail),
          const SizedBox(height: 8),
          RatingsReviews(
            ref: MediaRef(
              refId: 'archive:${widget.identifier}',
              kind: 'archive',
              title: widget.preview?.title ?? detail.title,
              posterUrl: widget.preview?.thumbnailUrl,
            ),
          ),
        ],
      ),
    );
  }

  Widget _primaryAction(TitleDetail detail) {
    final first = detail.videos.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: kAccent,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text('${first.qualityLabel} • Best available',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _playDownloadRow(detail, first),
      ],
    );
  }

  Widget _playDownloadRow(TitleDetail detail, VideoFile first) {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: () => _play(first, detail.title, poster: detail.backdropUrl),
            icon: const Icon(Icons.play_arrow),
            label: Text(
              detail.videos.length > 1 ? 'Play First' : 'Play',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: kSurfaceAlt,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: () => _download(first),
            icon: const Icon(Icons.download_rounded),
            label: const Text('Download'),
          ),
        ),
      ],
    );
  }

  Widget _episodeSection(TitleDetail detail) {
    if (detail.isSeries) {
      final seasons = detail.seasons;
      final seasonKeys = seasons.keys.toList();
      if (!seasonKeys.contains(_selectedSeason)) {
        _selectedSeason = seasonKeys.first;
      }
      final episodes = seasons[_selectedSeason]!;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('Episodes',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const Spacer(),
              _seasonDropdown(seasonKeys),
            ],
          ),
          const SizedBox(height: 10),
          ...episodes.asMap().entries.map(
                (e) => _episodeTile(detail, e.value, index: e.key + 1),
              ),
        ],
      );
    }

    // Non-series item with multiple parts.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('All Parts',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        ...detail.videos.asMap().entries.map(
              (e) => _episodeTile(detail, e.value, index: e.key + 1),
            ),
      ],
    );
  }

  Widget _seasonDropdown(List<int> seasons) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: kSurfaceAlt,
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: _selectedSeason,
          dropdownColor: kSurfaceAlt,
          borderRadius: BorderRadius.circular(8),
          items: seasons
              .map((s) => DropdownMenuItem(value: s, child: Text('Season $s')))
              .toList(),
          onChanged: (v) => setState(() => _selectedSeason = v ?? _selectedSeason),
        ),
      ),
    );
  }

  Widget _episodeTile(TitleDetail detail, VideoFile file, {required int index}) {
    final label = file.isEpisode
        ? 'E${file.episode}  ${file.label}'
        : (detail.videos.length > 1 ? 'Part $index  •  ${file.label}' : file.label);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: ListTile(
        onTap: () => _play(file, '${detail.title} — ${file.label}', poster: detail.backdropUrl),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            width: 64,
            height: 40,
            child: CachedNetworkImage(
              imageUrl: detail.backdropUrl,
              fit: BoxFit.cover,
              errorWidget: (_, __, ___) => Container(color: kSurfaceAlt),
            ),
          ),
        ),
        title: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          [file.qualityLabel, if (file.sizeLabel.isNotEmpty) file.sizeLabel].join('  •  '),
          style: const TextStyle(color: kMuted, fontSize: 12),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Download',
              icon: const Icon(Icons.download_rounded, size: 20),
              onPressed: () => _download(file),
            ),
            const Icon(Icons.play_circle_fill, color: kAccent),
          ],
        ),
      ),
    );
  }

  Widget _chip(String text) => Container(
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: kSurfaceAlt,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(text, style: const TextStyle(fontSize: 12, color: Colors.white)),
      );

  Widget _noPlayback() => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kSurface,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Row(
          children: [
            Icon(Icons.info_outline, color: kMuted),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'No streamable video found for this title.',
                style: TextStyle(color: kMuted),
              ),
            ),
          ],
        ),
      );

  Widget _loadingScaffold() => const Center(child: CircularProgressIndicator());

  Widget _errorScaffold(String message) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load this title.\n$message',
                textAlign: TextAlign.center, style: const TextStyle(color: kMuted)),
          ),
        ),
      );
}
