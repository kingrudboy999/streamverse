import 'package:flutter/material.dart';

import '../../theme.dart';
import 'trailer_stub.dart' if (dart.library.html) 'trailer_web.dart';

/// Shows a trailer preview. On web it plays a YouTube iframe inline in a modal;
/// on mobile it opens a modal with a thumbnail that launches the YouTube app.
Future<void> showTrailer(
    BuildContext context, String videoKey, String title) async {
  await showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (ctx) {
      return Dialog(
        backgroundColor: kSurface,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, color: Colors.white)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: kMuted),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: trailerSupportsInline
                    ? youtubeTrailerView(videoKey)
                    : _ThumbLauncher(videoKey: videoKey),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      );
    },
  );
}

class _ThumbLauncher extends StatelessWidget {
  final String videoKey;
  const _ThumbLauncher({required this.videoKey});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => openTrailerExternal(videoKey),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.network(
            'https://img.youtube.com/vi/$videoKey/hqdefault.jpg',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(color: kSurfaceAlt),
          ),
          Container(color: Colors.black38),
          const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.play_circle_fill, color: Colors.white, size: 64),
                SizedBox(height: 8),
                Text('Play trailer on YouTube',
                    style: TextStyle(color: Colors.white)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
