import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../screens/admin_screen.dart';
import '../screens/player_screen.dart';
import '../source_resolver.dart';
import '../theme.dart';
import '../tvmaze.dart';

Future<void> showEpisodeSources(BuildContext context, String showName, TvEpisode ep) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: kSurface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (_) => _SourcesSheet(
      heading: ep.name,
      subheading: 'S${ep.season} · E${ep.number}',
      image: ep.image,
      summary: ep.summary,
      future: SourceResolver().resolveEpisode(showName, ep.season, ep.number),
      playTitle: '$showName — S${ep.season}E${ep.number}',
      searchTitle: showName,
    ),
  );
}

Future<void> showTitleSources(BuildContext context, String title, {int? year, String? image}) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: kSurface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (_) => _SourcesSheet(
      heading: title,
      subheading: 'Find a legal source',
      image: image,
      summary: null,
      future: SourceResolver().resolveTitle(title, year: year),
      playTitle: title,
      searchTitle: title,
    ),
  );
}

class _SourcesSheet extends StatelessWidget {
  final String heading;
  final String subheading;
  final String? image;
  final String? summary;
  final Future<List<ResolvedSource>> future;
  final String playTitle;
  final String searchTitle;

  const _SourcesSheet({
    required this.heading,
    required this.subheading,
    required this.image,
    required this.summary,
    required this.future,
    required this.playTitle,
    required this.searchTitle,
  });

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      minChildSize: 0.4,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.all(20),
        children: [
          if (image != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: CachedNetworkImage(imageUrl: image!, fit: BoxFit.cover),
            ),
          const SizedBox(height: 12),
          Text(subheading, style: const TextStyle(color: kAccent, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(heading, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          if (summary != null) ...[
            const SizedBox(height: 8),
            Text(summary!, style: const TextStyle(color: Color(0xFFCFCFD6), height: 1.4)),
          ],
          const SizedBox(height: 18),
          const Text('Playable sources', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          FutureBuilder<List<ResolvedSource>>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Column(children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('Searching Internet Archive, Wikimedia & your Library for a legal source…',
                        textAlign: TextAlign.center, style: TextStyle(color: kMuted, fontSize: 12.5)),
                  ]),
                );
              }
              final sources = snapshot.data ?? const [];
              if (sources.isEmpty) return _unavailable(context);
              return Column(children: sources.map((s) => _sourceTile(context, s)).toList());
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _sourceTile(BuildContext context, ResolvedSource s) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: kSurfaceAlt, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.verified, color: kAccent, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Text('${s.provider}${s.license != null ? " · ${s.license}" : ""}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ),
            Text([if (s.quality != null) s.quality!, if (s.sizeLabel.isNotEmpty) s.sizeLabel].join(' · '),
                style: const TextStyle(color: kMuted, fontSize: 12)),
          ]),
          const SizedBox(height: 6),
          Text(s.label, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: kMuted, fontSize: 12)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: Colors.white, foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 10)),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => PlayerScreen(
                    url: s.playUrl,
                    title: playTitle,
                    downloadLink: s.downloadUrl,
                    track: true,
                    trackKind: 'episode',
                    trackPoster: image,
                  ),
                )),
                icon: const Icon(Icons.play_arrow, size: 20),
                label: const Text('Watch Now', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: kSurface, foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10)),
                onPressed: () => launchUrl(Uri.parse(s.downloadUrl),
                    webOnlyWindowName: '_blank', mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.download_rounded, size: 18),
                label: const Text('Download'),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _unavailable(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: kSurfaceAlt, borderRadius: BorderRadius.circular(10)),
      child: Column(
        children: [
          const Icon(Icons.videocam_off, color: kMuted, size: 40),
          const SizedBox(height: 10),
          const Text('Video currently unavailable',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text(
            'No legally-available free copy was found on the connected sources '
            '(Internet Archive, Wikimedia, your Library). StreamVerse never shows '
            'fake or unauthorized links.',
            textAlign: TextAlign.center,
            style: TextStyle(color: kMuted, fontSize: 12.5, height: 1.4),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: kAccent),
            onPressed: () => launchUrl(
              Uri.parse('https://www.justwatch.com/us/search?q=${Uri.encodeQueryComponent(searchTitle)}'),
              webOnlyWindowName: '_blank',
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(Icons.travel_explore),
            label: const Text('Where to watch (legal)'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AdminScreen()),
            ),
            icon: const Icon(Icons.add),
            label: const Text('Connect a licensed source (upload)'),
          ),
        ],
      ),
    );
  }
}
