import 'dart:collection';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../library.dart';
import '../personalization.dart';
import '../theme.dart';
import '../widgets/personalization_widgets.dart';
import 'player_screen.dart';

/// Detail page for an owner-hosted title: full-quality stream + download.
/// Handles both single movies and series (seasons/episodes).
class LibraryDetailScreen extends StatefulWidget {
  final LibraryMovie movie;
  const LibraryDetailScreen({super.key, required this.movie});

  @override
  State<LibraryDetailScreen> createState() => _LibraryDetailScreenState();
}

class _LibraryDetailScreenState extends State<LibraryDetailScreen> {
  final _service = LibraryService();
  Future<List<LibraryEpisode>>? _episodesFuture;
  int _selectedSeason = 1;

  @override
  void initState() {
    super.initState();
    if (widget.movie.isSeries) {
      _episodesFuture = _service.listEpisodes(widget.movie.id);
    }
  }

  Future<void> _download(String url) async {
    await launchUrl(Uri.parse(url),
        webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication);
  }

  void _play(String url, String title) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          url: url,
          title: title,
          downloadLink: url,
          track: true,
          trackKind: 'library',
          trackPoster: widget.movie.posterUrl,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.movie;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 320,
            pinned: true,
            backgroundColor: kBackground,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  if (m.posterUrl != null && m.posterUrl!.isNotEmpty)
                    CachedNetworkImage(
                      imageUrl: m.posterUrl!,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => Container(color: kSurface),
                    )
                  else
                    Container(color: kSurface),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, kBackground],
                        stops: [0.4, 1.0],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(m.title,
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                      ),
                      SaveButtons(
                        refBuilder: () => MediaRef(
                          refId: 'library:${m.id}',
                          kind: 'library',
                          title: m.title,
                          posterUrl: m.posterUrl,
                          payload: {
                            'id': m.id,
                            'videoUrl': m.videoUrl,
                            'isSeries': m.isSeries,
                            'year': m.year,
                            'genre': m.genre,
                            'quality': m.quality,
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (m.year != null) _chip('${m.year}'),
                      if (m.genre != null) _chip(m.genre!),
                      _chip(m.isSeries ? 'Series • My Library' : '${m.quality ?? "HD"} • My Library',
                          color: kAccent),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (!m.isSeries) _movieActions(m),
                  if (m.description != null) ...[
                    const SizedBox(height: 18),
                    Text(m.description!,
                        style: const TextStyle(
                            color: Color(0xFFCFCFD6), height: 1.45, fontSize: 14)),
                  ],
                  if (m.isSeries) ...[
                    const SizedBox(height: 22),
                    _episodesSection(),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _movieActions(LibraryMovie m) {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: m.videoUrl == null ? null : () => _play(m.videoUrl!, m.title),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Play', style: TextStyle(fontWeight: FontWeight.w700)),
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
            onPressed: m.videoUrl == null ? null : () => _download(m.videoUrl!),
            icon: const Icon(Icons.download_rounded),
            label: const Text('Download'),
          ),
        ),
      ],
    );
  }

  Widget _episodesSection() {
    return FutureBuilder<List<LibraryEpisode>>(
      future: _episodesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: Padding(
            padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
        }
        final eps = snapshot.data ?? const [];
        if (eps.isEmpty) {
          return const Text('No episodes uploaded yet.',
              style: TextStyle(color: kMuted));
        }
        final seasons = SplayTreeMap<int, List<LibraryEpisode>>();
        for (final e in eps) {
          seasons.putIfAbsent(e.season, () => []).add(e);
        }
        final seasonKeys = seasons.keys.toList();
        if (!seasonKeys.contains(_selectedSeason)) _selectedSeason = seasonKeys.first;
        final current = seasons[_selectedSeason]!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('Episodes',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const Spacer(),
                if (seasonKeys.length > 1)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                        color: kSurfaceAlt, borderRadius: BorderRadius.circular(8)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: _selectedSeason,
                        dropdownColor: kSurfaceAlt,
                        items: seasonKeys
                            .map((s) => DropdownMenuItem(value: s, child: Text('Season $s')))
                            .toList(),
                        onChanged: (v) => setState(() => _selectedSeason = v ?? _selectedSeason),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            ...current.map(_episodeTile),
          ],
        );
      },
    );
  }

  Widget _episodeTile(LibraryEpisode e) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
      child: ListTile(
        onTap: e.videoUrl == null
            ? null
            : () => _play(e.videoUrl!, '${widget.movie.title} — ${e.label}'),
        leading: CircleAvatar(
          backgroundColor: kSurfaceAlt,
          child: Text('${e.episode}', style: const TextStyle(color: Colors.white)),
        ),
        title: Text('E${e.episode}  ${e.label}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (e.videoUrl != null)
              IconButton(
                tooltip: 'Download',
                icon: const Icon(Icons.download_rounded, size: 20),
                onPressed: () => _download(e.videoUrl!),
              ),
            const Icon(Icons.play_circle_fill, color: kAccent),
          ],
        ),
      ),
    );
  }

  Widget _chip(String text, {Color color = kSurfaceAlt}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(5)),
        child: Text(text,
            style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w600)),
      );
}
