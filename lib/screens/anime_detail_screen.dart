import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../jikan.dart';
import '../personalization.dart';
import '../theme.dart';
import '../widgets/episode_sources.dart';
import '../widgets/ken_burns.dart';
import '../widgets/personalization_widgets.dart';

/// Anime detail (Jikan metadata). Metadata only — Jikan hosts no episodes, so
/// this offers info + a legal "Where to watch".
class AnimeDetailScreen extends StatelessWidget {
  final Anime anime;
  const AnimeDetailScreen({super.key, required this.anime});

  @override
  Widget build(BuildContext context) {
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
                  if (anime.imageUrl != null)
                    KenBurnsImage(url: anime.imageUrl!)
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
                        child: Text(anime.title,
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                      ),
                      SaveButtons(
                        refBuilder: () => MediaRef(
                          refId: 'anime:${anime.id}',
                          kind: 'anime',
                          title: anime.title,
                          posterUrl: anime.imageUrl,
                          payload: {'id': anime.id},
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    if (anime.score != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(5)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.star, size: 13, color: Colors.white),
                          const SizedBox(width: 3),
                          Text(anime.score!.toStringAsFixed(1),
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    if (anime.year != null) _chip(anime.year!),
                    if (anime.type != null) _chip(anime.type!),
                    if (anime.episodes != null) _chip('${anime.episodes} eps'),
                    if (anime.status != null) _chip(anime.status!),
                  ]),
                  if (anime.genres.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 6, children: anime.genres.map(_genre).toList()),
                  ],
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                            backgroundColor: kAccent,
                            padding: const EdgeInsets.symmetric(vertical: 14)),
                        onPressed: () => showTitleSources(context, anime.title,
                            year: int.tryParse(anime.year ?? ''), image: anime.imageUrl),
                        icon: const Icon(Icons.search),
                        label: const Text('Find Playable Sources',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                            backgroundColor: kSurfaceAlt,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14)),
                        onPressed: () => launchUrl(
                          Uri.parse('https://www.justwatch.com/us/search?q=${Uri.encodeQueryComponent(anime.title)}'),
                          webOnlyWindowName: '_blank',
                          mode: LaunchMode.externalApplication,
                        ),
                        icon: const Icon(Icons.travel_explore, size: 18),
                        label: const Text('Where to watch'),
                      ),
                    ),
                  ]),
                  if (anime.synopsis != null) ...[
                    const SizedBox(height: 18),
                    Text(anime.synopsis!,
                        style: const TextStyle(color: Color(0xFFCFCFD6), height: 1.45, fontSize: 14)),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
                    child: const Text(
                      'Info from Jikan (MyAnimeList). "Find Playable Sources" checks free '
                      'legal sources (Internet Archive, Wikimedia, your Library) — many '
                      'classic/public-domain cartoons & anime are watchable there. Licensed '
                      'anime isn\'t free, so use "Where to watch".',
                      style: TextStyle(color: kMuted, fontSize: 12.5, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: kSurfaceAlt, borderRadius: BorderRadius.circular(5)),
        child: Text(t, style: const TextStyle(fontSize: 12, color: Colors.white)),
      );

  Widget _genre(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          border: Border.all(color: kAccent.withValues(alpha: 0.6)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(t, style: const TextStyle(fontSize: 12, color: Colors.white)),
      );
}
