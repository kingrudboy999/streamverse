import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../downloads/app_downloads.dart';
import '../theme.dart';

/// In-app Downloads + offline library.
class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  final _dm = AppDownloads.instance;

  @override
  void initState() {
    super.initState();
    _dm.load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: kBackground, title: const Text('Downloads')),
      body: !_dm.supported
          ? _webMessage()
          : AnimatedBuilder(
              animation: _dm,
              builder: (context, _) {
                final items = _dm.items;
                if (items.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Text('No downloads yet. Tap Download on any playable title.',
                          textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _tile(items[i]),
                );
              },
            ),
    );
  }

  Widget _webMessage() => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.download_for_offline, color: kMuted, size: 48),
              SizedBox(height: 14),
              Text('In-app downloads & offline playback are available in the StreamVerse Android app.',
                  textAlign: TextAlign.center, style: TextStyle(color: kMuted, fontSize: 14)),
              SizedBox(height: 8),
              Text('On the web, the Download buttons save files through your browser.',
                  textAlign: TextAlign.center, style: TextStyle(color: kMuted, fontSize: 12.5)),
            ],
          ),
        ),
      );

  Widget _tile(DlItem it) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              width: 54,
              height: 54,
              child: it.poster != null && it.poster!.isNotEmpty
                  ? CachedNetworkImage(imageUrl: it.poster!, fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => Container(color: kSurfaceAlt, child: const Icon(Icons.movie, color: kMuted)))
                  : Container(color: kSurfaceAlt, child: const Icon(Icons.movie, color: kMuted)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(it.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 6),
                if (it.isDownloading) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: it.progress > 0 ? it.progress : null,
                      minHeight: 4,
                      backgroundColor: kSurfaceAlt,
                      valueColor: const AlwaysStoppedAnimation(kAccent),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    it.total > 0
                        ? '${(it.progress * 100).toStringAsFixed(0)}% of ${it.sizeLabel}'
                        : 'Downloading… ${it.sizeLabel}',
                    style: const TextStyle(color: kMuted, fontSize: 11),
                  ),
                ] else
                  Text(
                    it.isDone ? 'Downloaded · ${it.sizeLabel}' : 'Failed — tap ⋯ to remove & retry',
                    style: TextStyle(color: it.isFailed ? Colors.orange : kMuted, fontSize: 11.5),
                  ),
              ],
            ),
          ),
          if (it.isDone)
            IconButton(
              tooltip: 'Play offline',
              icon: const Icon(Icons.play_circle_fill, color: kAccent),
              onPressed: () => playOffline(context, it),
            ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline, color: kMuted),
            onPressed: () => _dm.delete(it.id),
          ),
        ],
      ),
    );
  }
}
