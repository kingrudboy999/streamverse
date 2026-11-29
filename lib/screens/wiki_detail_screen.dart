import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../downloads/download_actions.dart';
import '../personalization.dart';
import '../theme.dart';
import '../widgets/personalization_widgets.dart';
import '../wikimedia.dart';
import 'player_screen.dart';

/// Detail page for a freely-licensed Wikimedia Commons video: play, download,
/// and the licence + attribution the CC licence requires.
class WikiDetailScreen extends StatelessWidget {
  final WikiVideo video;
  const WikiDetailScreen({super.key, required this.video});

  Future<void> _open(String url) async {
    await launchUrl(Uri.parse(url),
        webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: kBackground, title: const Text('Wikimedia Commons')),
      body: ListView(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: video.thumbUrl != null
                ? CachedNetworkImage(
                    imageUrl: video.thumbUrl!,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => Container(
                        color: kSurface, child: const Icon(Icons.movie, color: kMuted, size: 48)),
                  )
                : Container(color: kSurface, child: const Icon(Icons.movie, color: kMuted, size: 48)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(video.title,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    ),
                    SaveButtons(
                      refBuilder: () => MediaRef(
                        refId: 'wiki:${video.url}',
                        kind: 'wiki',
                        title: video.title,
                        posterUrl: video.thumbUrl,
                        payload: {
                          'url': video.url,
                          'mime': video.mime,
                          'size': video.sizeBytes,
                          'width': video.width,
                          'height': video.height,
                          'license': video.license,
                          'author': video.author,
                          'filePageUrl': video.filePageUrl,
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  _chip('${video.qualityLabel} • Best available', color: kAccent),
                  if (video.sizeLabel.isNotEmpty) _chip(video.sizeLabel),
                  _chip(video.mime.replaceAll('video/', '').replaceAll('application/', '').toUpperCase()),
                  if (video.license != null) _chip(video.license!),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  if (video.browserPlayable)
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 14)),
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => PlayerScreen(
                              url: video.url,
                              title: video.title,
                              downloadLink: video.url,
                              track: true,
                              trackKind: 'wiki',
                              trackPoster: video.thumbUrl),
                        )),
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Play', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                  if (video.browserPlayable) const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: kSurfaceAlt,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14)),
                      onPressed: () => startDownload(context, video.url, video.title, poster: video.thumbUrl),
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('Download'),
                    ),
                  ),
                ]),
                if (video.description != null) ...[
                  const SizedBox(height: 18),
                  Text(video.description!,
                      style: const TextStyle(color: Color(0xFFCFCFD6), height: 1.45, fontSize: 14)),
                ],
                const SizedBox(height: 20),
                _attribution(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _attribution() => GestureDetector(
        onTap: () => _open(video.filePageUrl),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: kSurfaceAlt),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Attribution', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(
                '"${video.title}"'
                '${video.author != null ? " by ${video.author}" : ""}'
                '${video.license != null ? " — licensed under ${video.license}" : ""}.',
                style: const TextStyle(color: kMuted, fontSize: 12.5, height: 1.4),
              ),
              const SizedBox(height: 6),
              const Row(children: [
                Icon(Icons.open_in_new, size: 14, color: kMuted),
                SizedBox(width: 6),
                Text('Source: Wikimedia Commons (tap to view file page)',
                    style: TextStyle(color: Colors.white, fontSize: 12)),
              ]),
            ],
          ),
        ),
      );

  Widget _chip(String text, {Color color = kSurfaceAlt}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(5)),
        child: Text(text,
            style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w600)),
      );
}
