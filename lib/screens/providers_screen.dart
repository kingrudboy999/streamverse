import 'package:flutter/material.dart';

import '../providers.dart';
import '../theme.dart';

/// Provider management surface: shows every connected source, its type and
/// capabilities. "Available Now" is powered by the playable providers;
/// "Discover" by the metadata ones.
class ProvidersScreen extends StatelessWidget {
  const ProvidersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: kBackground, title: const Text('Connected Providers')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _group('▶ Playable sources (feed "Available Now")', playableProviders),
          const SizedBox(height: 10),
          _group('🔎 Metadata / discovery (feed "Discover")', metadataProviders),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
            child: const Text(
              'Adding a new source: implement an adapter (like the Internet Archive / '
              'Wikimedia services), register it in providers.dart, and surface its rows. '
              'Only legally-usable providers are accepted — StreamVerse never connects to '
              'unauthorized/pirate sources.',
              style: TextStyle(color: kMuted, fontSize: 12.5, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }

  Widget _group(String title, List<MediaProvider> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 10, 2, 10),
          child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        ),
        ...items.map(_tile),
      ],
    );
  }

  Widget _tile(MediaProvider p) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(p.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: p.enabled ? const Color(0xFF1E7A3A) : kSurfaceAlt,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(p.enabled ? 'Connected' : 'Off',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 6),
          Text(p.description, style: const TextStyle(color: kMuted, fontSize: 12.5, height: 1.4)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 6, children: [
            _cap(p.isPlayable ? 'Playable' : 'Metadata only', p.isPlayable ? kAccent : kSurfaceAlt),
            if (p.canStream) _cap('Stream', kSurfaceAlt),
            if (p.canDownload) _cap('Download', kSurfaceAlt),
            _cap(p.licensing, kSurfaceAlt),
          ]),
        ],
      ),
    );
  }

  Widget _cap(String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(5)),
        child: Text(t, style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600)),
      );
}
