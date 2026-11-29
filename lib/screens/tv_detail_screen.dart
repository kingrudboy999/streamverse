import 'dart:collection';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../personalization.dart';
import '../share.dart';
import '../theme.dart';
import '../tvmaze.dart';
import '../widgets/episode_sources.dart';
import '../widgets/ken_burns.dart';
import '../widgets/ratings_reviews.dart';
import '../widgets/personalization_widgets.dart';

/// TV show detail (TVmaze metadata): artwork, synopsis, genres, rating, cast,
/// and seasons/episodes. Metadata only — no streaming.
class TvDetailScreen extends StatefulWidget {
  final TvShow show;
  const TvDetailScreen({super.key, required this.show});

  @override
  State<TvDetailScreen> createState() => _TvDetailScreenState();
}

class _TvDetailScreenState extends State<TvDetailScreen> {
  final _service = TvmazeService();
  late Future<TvShowDetail> _future;
  int _selectedSeason = 1;

  @override
  void initState() {
    super.initState();
    _future = _service.getDetail(widget.show.id);
  }

  Future<void> _openTvmaze() async {
    await launchUrl(Uri.parse(widget.show.tvmazeUrl),
        webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<TvShowDetail>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _error('${snapshot.error}');
          }
          return _content(snapshot.data!);
        },
      ),
    );
  }

  Widget _content(TvShowDetail detail) {
    final s = detail.show;
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          expandedHeight: 340,
          pinned: true,
          backgroundColor: kBackground,
          actions: [
            IconButton(
              tooltip: 'Share',
              icon: const Icon(Icons.share_outlined),
              onPressed: () => shareLink(context, title: s.name),
            ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(
              fit: StackFit.expand,
              children: [
                if (s.imageOriginal != null)
                  KenBurnsImage(url: s.imageOriginal!)
                else
                  Container(color: kSurface),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, kBackground],
                      stops: [0.35, 1.0],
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
                      child: Text(s.name,
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                    ),
                    SaveButtons(
                      refBuilder: () => MediaRef(
                        refId: 'tv:${s.id}',
                        kind: 'tv',
                        title: s.name,
                        posterUrl: s.imageMedium,
                        payload: {'id': s.id, 'backdrop': s.imageOriginal},
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (s.rating != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(5)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.star, size: 13, color: Colors.white),
                          const SizedBox(width: 3),
                          Text(s.rating!.toStringAsFixed(1),
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    if (s.year != null) _chip(s.year!),
                    if (s.network != null) _chip(s.network!),
                    if (s.status != null) _chip(s.status!),
                  ],
                ),
                if (s.genres.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 6, children: s.genres.map(_genreChip).toList()),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: kAccent,
                        padding: const EdgeInsets.symmetric(vertical: 14)),
                    onPressed: () =>
                        showTitleSources(context, s.name, year: int.tryParse(s.year ?? '')),
                    icon: const Icon(Icons.search),
                    label: const Text('Find Playable Sources',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
                if (detail.nextEpisode != null) ...[
                  const SizedBox(height: 12),
                  _nextEpisodeCard(detail.nextEpisode!),
                ],
                const SizedBox(height: 12),
                _metadataNote(),
                if (s.summary != null) ...[
                  const SizedBox(height: 16),
                  Text(s.summary!,
                      style: const TextStyle(color: Color(0xFFCFCFD6), height: 1.45, fontSize: 14)),
                ],
                if (s.scheduleDays.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Airs ${s.scheduleDays.join(", ")}${s.scheduleTime != null && s.scheduleTime!.isNotEmpty ? " at ${s.scheduleTime}" : ""}'
                    '${s.network != null ? " on ${s.network}" : ""}',
                    style: const TextStyle(color: kMuted, fontSize: 13),
                  ),
                ],
                if (detail.cast.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _sectionTitle('Cast'),
                  const SizedBox(height: 10),
                  _castRow(detail.cast),
                ],
                if (detail.crew.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _sectionTitle('Crew'),
                  const SizedBox(height: 10),
                  _crewList(detail.crew),
                ],
                if (detail.episodes.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _episodesSection(detail),
                ],
                const SizedBox(height: 22),
                RatingsReviews(
                  ref: MediaRef(
                    refId: 'tv:${s.id}',
                    kind: 'tv',
                    title: s.name,
                    posterUrl: s.imageMedium,
                  ),
                ),
                const SizedBox(height: 26),
                _attribution(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _nextEpisodeCard(TvEpisode e) {
    final when = e.airdate != null && e.airdate!.isNotEmpty ? e.airdate : 'TBA';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kAccent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kAccent.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.schedule, color: kAccent, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Next episode • $when',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                const SizedBox(height: 2),
                Text('S${e.season}E${e.number} — ${e.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: kMuted, fontSize: 12.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _metadataNote() => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
        child: const Row(children: [
          Icon(Icons.info_outline, color: kMuted, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Info is from TVmaze (metadata only). Tap an episode or "Find Playable '
              'Sources" to search legal providers (Internet Archive, Wikimedia, your '
              'Library) for a real downloadable file.',
              style: TextStyle(color: kMuted, fontSize: 12.5, height: 1.4),
            ),
          ),
        ]),
      );

  Widget _castRow(List<TvCast> cast) {
    return SizedBox(
      height: 150,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cast.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final c = cast[i];
          return SizedBox(
            width: 92,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 92,
                    height: 92,
                    child: c.personImage != null
                        ? CachedNetworkImage(
                            imageUrl: c.personImage!,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => Container(
                                color: kSurfaceAlt,
                                child: const Icon(Icons.person, color: kMuted)),
                          )
                        : Container(color: kSurfaceAlt, child: const Icon(Icons.person, color: kMuted)),
                  ),
                ),
                const SizedBox(height: 5),
                Text(c.personName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                Text(c.characterName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: kMuted)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _crewList(List<TvCrew> crew) {
    final seen = <String>{};
    final items = <TvCrew>[];
    for (final c in crew) {
      final key = '${c.job}|${c.personName}';
      if (seen.add(key)) items.add(c);
      if (items.length >= 12) break;
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items
          .map((c) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(8)),
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(fontSize: 12.5),
                    children: [
                      TextSpan(text: '${c.job}: ', style: const TextStyle(color: kMuted)),
                      TextSpan(text: c.personName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ))
          .toList(),
    );
  }

  Widget _episodesSection(TvShowDetail detail) {
    final seasons = SplayTreeMap<int, List<TvEpisode>>();
    for (final e in detail.episodes) {
      seasons.putIfAbsent(e.season, () => []).add(e);
    }
    final keys = seasons.keys.toList();
    if (!keys.contains(_selectedSeason)) _selectedSeason = keys.first;
    final eps = seasons[_selectedSeason]!..sort((a, b) => a.number.compareTo(b.number));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _sectionTitle('Episodes'),
            const Spacer(),
            if (keys.length > 1)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: kSurfaceAlt, borderRadius: BorderRadius.circular(8)),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _selectedSeason,
                    dropdownColor: kSurfaceAlt,
                    items: keys.map((s) => DropdownMenuItem(value: s, child: Text('Season $s'))).toList(),
                    onChanged: (v) => setState(() => _selectedSeason = v ?? _selectedSeason),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        ...eps.map(_episodeTile),
      ],
    );
  }

  Widget _episodeTile(TvEpisode e) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
      child: ListTile(
        onTap: () => _showEpisode(e),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            width: 70,
            height: 44,
            child: e.image != null
                ? CachedNetworkImage(imageUrl: e.image!, fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => Container(color: kSurfaceAlt))
                : Container(color: kSurfaceAlt),
          ),
        ),
        title: Text('E${e.number}  ${e.name}',
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        subtitle: Text(
          [if (e.airdate != null) e.airdate!, if (e.runtime != null) '${e.runtime}m',
            if (e.rating != null) '★ ${e.rating!.toStringAsFixed(1)}'].join('  •  '),
          style: const TextStyle(color: kMuted, fontSize: 12),
        ),
        trailing: const Icon(Icons.chevron_right, color: kMuted),
      ),
    );
  }

  void _showEpisode(TvEpisode e) {
    // Resolve a real, legal playable/downloadable source for this episode.
    showEpisodeSources(context, widget.show.name, e);
  }

  Widget _attribution() => GestureDetector(
        onTap: _openTvmaze,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: kSurfaceAlt),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(children: [
            const Icon(Icons.open_in_new, size: 16, color: kMuted),
            const SizedBox(width: 8),
            Expanded(
              child: RichText(
                text: const TextSpan(
                  style: TextStyle(color: kMuted, fontSize: 12, height: 1.4),
                  children: [
                    TextSpan(text: 'Data & images from '),
                    TextSpan(text: 'TVmaze.com', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    TextSpan(text: ', licensed under CC BY-SA. Tap to view the source page.'),
                  ],
                ),
              ),
            ),
          ]),
        ),
      );

  Widget _sectionTitle(String t) =>
      Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700));

  Widget _chip(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: kSurfaceAlt, borderRadius: BorderRadius.circular(5)),
        child: Text(text, style: const TextStyle(fontSize: 12, color: Colors.white)),
      );

  Widget _genreChip(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          border: Border.all(color: kAccent.withValues(alpha: 0.6)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text, style: const TextStyle(fontSize: 12, color: Colors.white)),
      );

  Widget _error(String msg) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load show.\n$msg',
                textAlign: TextAlign.center, style: const TextStyle(color: kMuted)),
          ),
        ),
      );
}
