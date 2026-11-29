import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../itunes.dart';
import '../personalization.dart';
import '../theme.dart';
import '../widgets/personalization_widgets.dart';
import 'player_screen.dart';

/// Detail page for a current (copyrighted) movie: poster, synopsis, trailer,
/// and a legal "Watch on Apple TV" link. No download — these are not ours to host.
class CurrentDetailScreen extends StatefulWidget {
  final CurrentMovie movie;
  const CurrentDetailScreen({super.key, required this.movie});

  @override
  State<CurrentDetailScreen> createState() => _CurrentDetailScreenState();
}

class _CurrentDetailScreenState extends State<CurrentDetailScreen> {
  final _service = ItunesService();
  late Future<CurrentMovieDetail?> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<CurrentMovieDetail?> _load() async {
    try {
      return await _service.lookup(widget.movie.id);
    } catch (_) {
      return null; // fall back to the summary data we already have
    }
  }

  Future<void> _open(String url) async {
    await launchUrl(Uri.parse(url),
        webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication);
  }

  void _playTrailer(String url, String title) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerScreen(url: url, title: '$title — Trailer'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.movie;
    return Scaffold(
      body: FutureBuilder<CurrentMovieDetail?>(
        future: _future,
        builder: (context, snapshot) {
          final d = snapshot.data;
          final poster = d?.posterUrl ?? m.posterUrl;
          final title = d?.title ?? m.title;
          final genre = d?.genre ?? m.genre;
          final year = d?.year ?? m.year;
          final loading = snapshot.connectionState == ConnectionState.waiting;

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 360,
                pinned: true,
                backgroundColor: kBackground,
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      CachedNetworkImage(
                        imageUrl: poster,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => Container(color: kSurface),
                      ),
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
                            child: Text(title,
                                style: const TextStyle(
                                    fontSize: 24, fontWeight: FontWeight.w800)),
                          ),
                          SaveButtons(
                            refBuilder: () => MediaRef(
                              refId: 'current:${m.id}',
                              kind: 'current',
                              title: title,
                              posterUrl: poster,
                              payload: {
                                'id': m.id,
                                'year': year,
                                'genre': genre,
                                'appleUrl': d?.appleUrl ?? m.appleUrl,
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (year != null) _chip(year),
                          if (genre != null) _chip(genre),
                          if (d?.rating != null && d!.rating!.isNotEmpty) _chip(d.rating!),
                          _chip('Apple TV', color: kAccent),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (loading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: LinearProgressIndicator(minHeight: 2),
                        ),
                      Row(
                        children: [
                          if (d?.trailerUrl != null)
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                ),
                                onPressed: () => _playTrailer(d!.trailerUrl!, title),
                                icon: const Icon(Icons.play_arrow),
                                label: const Text('Play Trailer',
                                    style: TextStyle(fontWeight: FontWeight.w700)),
                              ),
                            ),
                          if (d?.trailerUrl != null) const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: kSurfaceAlt,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                              onPressed: () {
                                final link = d?.appleUrl ?? m.appleUrl;
                                if (link != null) _open(link);
                              },
                              icon: const Icon(Icons.open_in_new, size: 18),
                              label: const Text('Watch on Apple TV'),
                            ),
                          ),
                        ],
                      ),
                      if (d?.description != null) ...[
                        const SizedBox(height: 18),
                        Text(d!.description!,
                            style: const TextStyle(
                                color: Color(0xFFCFCFD6), height: 1.45, fontSize: 14)),
                      ],
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: kSurface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.info_outline, color: kMuted, size: 20),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'This is a current release. Watch the trailer here, '
                                'then stream or rent the full film legally on Apple TV.',
                                style: TextStyle(color: kMuted, fontSize: 12.5, height: 1.4),
                              ),
                            ),
                          ],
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

  Widget _chip(String text, {Color color = kSurfaceAlt}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(text,
            style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w600)),
      );
}
