import 'package:flutter/material.dart';

import '../cinemeta.dart';
import '../personalization.dart';
import '../theme.dart';
import '../wikidata.dart';
import '../widgets/episode_sources.dart';
import '../widgets/ken_burns.dart';
import '../widgets/personalization_widgets.dart';

/// Cinemeta detail (metadata). Offers Watchlist/Favourite/Share, a source
/// search ("Find Playable Sources") and legal "Where to watch" via that sheet.
class CinemetaDetailScreen extends StatefulWidget {
  final CineItem item;
  const CinemetaDetailScreen({super.key, required this.item});

  @override
  State<CinemetaDetailScreen> createState() => _CinemetaDetailScreenState();
}

class _CinemetaDetailScreenState extends State<CinemetaDetailScreen> {
  final _service = CinemetaService();
  final _wd = WikidataService();
  late Future<CineItem> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<CineItem> _load() async {
    final full = await _service.meta(widget.item.type, widget.item.id);
    return full ?? widget.item;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<CineItem>(
        future: _future,
        builder: (context, snapshot) {
          final m = snapshot.data ?? widget.item;
          final backdrop = m.background ?? m.poster;
          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 320,
                pinned: true,
                backgroundColor: kBackground,
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(fit: StackFit.expand, children: [
                    if (backdrop != null) KenBurnsImage(url: backdrop) else Container(color: kSurface),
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
                  ]),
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
                            child: Text(m.name,
                                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                          ),
                          SaveButtons(
                            refBuilder: () => MediaRef(
                              refId: 'cine:${m.type}:${m.id}',
                              kind: 'cine',
                              title: m.name,
                              posterUrl: m.poster,
                              payload: {'type': m.type, 'id': m.id},
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, runSpacing: 6, children: [
                        if (m.imdbRating != null && m.imdbRating!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(5)),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.star, size: 13, color: Colors.white),
                              const SizedBox(width: 3),
                              Text(m.imdbRating!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            ]),
                          ),
                        if (m.cleanYear != null) _chip(m.cleanYear!),
                        _chip(m.type == 'series' ? 'Series' : 'Movie'),
                        ...m.genres.take(3).map(_chip),
                      ]),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                              backgroundColor: kAccent, padding: const EdgeInsets.symmetric(vertical: 14)),
                          onPressed: () => showTitleSources(context, m.name,
                              year: int.tryParse(m.cleanYear ?? ''), image: backdrop),
                          icon: const Icon(Icons.search),
                          label: const Text('Find Playable Sources',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ),
                      if (m.description != null) ...[
                        const SizedBox(height: 18),
                        Text(m.description!,
                            style: const TextStyle(color: Color(0xFFCFCFD6), height: 1.45, fontSize: 14)),
                      ],
                      if (m.cast.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text('Cast: ${m.cast.take(6).join(", ")}',
                            style: const TextStyle(color: kMuted, fontSize: 13)),
                      ],
                      _facts(m.id),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
                        child: const Text(
                          'Metadata from Cinemeta. Use "Find Playable Sources" to check Internet '
                          'Archive / Wikimedia / your Library, or find where to watch legally.',
                          style: TextStyle(color: kMuted, fontSize: 12.5, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _facts(String imdbId) {
    return FutureBuilder<WikiFacts?>(
      future: _wd.factsByImdb(imdbId),
      builder: (context, snapshot) {
        final f = snapshot.data;
        if (f == null || f.isEmpty) return const SizedBox.shrink();
        final parts = <String>[
          if (f.directors.isNotEmpty) 'Directed by ${f.directors.take(2).join(", ")}',
          if (f.countries.isNotEmpty) f.countries.take(2).join(", "),
          if (f.releaseDate != null) 'Released ${f.releaseDate}',
        ];
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.public, size: 15, color: kMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text('${parts.join("  ·  ")}  — Wikidata',
                    style: const TextStyle(color: kMuted, fontSize: 12.5, height: 1.4)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _chip(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: kSurfaceAlt, borderRadius: BorderRadius.circular(5)),
        child: Text(t, style: const TextStyle(fontSize: 12, color: Colors.white)),
      );
}
