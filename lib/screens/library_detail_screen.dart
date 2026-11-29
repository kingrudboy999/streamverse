import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../library.dart';
import '../theme.dart';
import 'player_screen.dart';

/// Detail page for an owner-hosted movie: full-quality stream + download.
class LibraryDetailScreen extends StatelessWidget {
  final LibraryMovie movie;
  const LibraryDetailScreen({super.key, required this.movie});

  Future<void> _download() async {
    if (movie.videoUrl == null) return;
    await launchUrl(Uri.parse(movie.videoUrl!),
        webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication);
  }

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
                  if (movie.posterUrl != null)
                    CachedNetworkImage(
                      imageUrl: movie.posterUrl!,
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
                  Text(movie.title,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (movie.year != null) _chip('${movie.year}'),
                      if (movie.genre != null) _chip(movie.genre!),
                      _chip('${movie.quality ?? "HD"} • My Library', color: kAccent),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: movie.videoUrl == null
                              ? null
                              : () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => PlayerScreen(
                                        url: movie.videoUrl!,
                                        title: movie.title,
                                        downloadLink: movie.videoUrl,
                                      ),
                                    ),
                                  ),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Play',
                              style: TextStyle(fontWeight: FontWeight.w700)),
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
                          onPressed: movie.videoUrl == null ? null : _download,
                          icon: const Icon(Icons.download_rounded),
                          label: const Text('Download'),
                        ),
                      ),
                    ],
                  ),
                  if (movie.description != null) ...[
                    const SizedBox(height: 18),
                    Text(movie.description!,
                        style: const TextStyle(
                            color: Color(0xFFCFCFD6), height: 1.45, fontSize: 14)),
                  ],
                ],
              ),
            ),
          ),
        ],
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
