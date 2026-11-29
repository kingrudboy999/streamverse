import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'add_to_collection.dart';
import '../cinemeta.dart';
import '../itunes.dart';
import '../jikan.dart';
import '../library.dart';
import '../personalization.dart';
import '../screens/anime_detail_screen.dart';
import '../screens/cinemeta_detail_screen.dart';
import '../screens/current_detail_screen.dart';
import '../screens/detail_screen.dart';
import '../screens/library_detail_screen.dart';
import '../screens/tv_detail_screen.dart';
import '../screens/wiki_detail_screen.dart';
import '../theme.dart';
import '../tvmaze.dart';
import '../wikimedia.dart';

int? _int(dynamic v) => v is int ? v : int.tryParse(v?.toString() ?? '');

/// Re-opens a saved item in the correct detail screen.
void openMediaRef(BuildContext context, MediaRef ref) {
  final p = ref.payload;
  Widget? screen;
  switch (ref.kind) {
    case 'archive':
      screen = DetailScreen(identifier: p['identifier']?.toString() ?? ref.refId.split(':').last);
      break;
    case 'tv':
      screen = TvDetailScreen(
        show: TvShow(
          id: _int(p['id']) ?? 0,
          name: ref.title,
          imageMedium: ref.posterUrl,
          imageOriginal: p['backdrop']?.toString() ?? ref.posterUrl,
        ),
      );
      break;
    case 'current':
      screen = CurrentDetailScreen(
        movie: CurrentMovie(
          id: p['id']?.toString() ?? ref.refId.split(':').last,
          title: ref.title,
          posterUrl: ref.posterUrl ?? '',
          year: p['year']?.toString(),
          genre: p['genre']?.toString(),
          appleUrl: p['appleUrl']?.toString(),
        ),
      );
      break;
    case 'wiki':
      screen = WikiDetailScreen(
        video: WikiVideo(
          title: ref.title,
          url: p['url']?.toString() ?? '',
          mime: p['mime']?.toString() ?? '',
          thumbUrl: ref.posterUrl,
          sizeBytes: _int(p['size']),
          width: _int(p['width']),
          height: _int(p['height']),
          license: p['license']?.toString(),
          author: p['author']?.toString(),
          filePageUrl: p['filePageUrl']?.toString() ?? '',
        ),
      );
      break;
    case 'cine':
      screen = CinemetaDetailScreen(
        item: CineItem(
          id: p['id']?.toString() ?? '',
          type: p['type']?.toString() ?? 'movie',
          name: ref.title,
          poster: ref.posterUrl,
        ),
      );
      break;
    case 'anime':
      screen = AnimeDetailScreen(
        anime: Anime(id: _int(p['id']) ?? 0, title: ref.title, imageUrl: ref.posterUrl),
      );
      break;
    case 'library':
      screen = LibraryDetailScreen(
        movie: LibraryMovie(
          id: p['id']?.toString() ?? ref.refId.split(':').last,
          title: ref.title,
          posterUrl: ref.posterUrl,
          videoUrl: p['videoUrl']?.toString(),
          isSeries: p['isSeries'] == true,
          year: _int(p['year']),
          genre: p['genre']?.toString(),
          quality: p['quality']?.toString(),
        ),
      );
      break;
  }
  if (screen != null) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen!));
  }
}

/// Watchlist + Favourite toggle buttons for any detail screen.
class SaveButtons extends StatefulWidget {
  final MediaRef Function() refBuilder;
  const SaveButtons({super.key, required this.refBuilder});

  @override
  State<SaveButtons> createState() => _SaveButtonsState();
}

class _SaveButtonsState extends State<SaveButtons> {
  final _svc = PersonalizationService();
  bool _inWatch = false;
  bool _inFav = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_svc.isSignedIn) {
      setState(() => _ready = true);
      return;
    }
    try {
      final ref = widget.refBuilder();
      final w = await _svc.contains(kWatchlist, ref.refId);
      final f = await _svc.contains(kFavorite, ref.refId);
      if (mounted) setState(() { _inWatch = w; _inFav = f; _ready = true; });
    } catch (_) {
      if (mounted) setState(() => _ready = true);
    }
  }

  Future<void> _toggle(String list) async {
    if (!_svc.isSignedIn) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Sign in (profile icon on the home screen) to save items.'),
      ));
      return;
    }
    try {
      final now = await _svc.toggle(list, widget.refBuilder());
      setState(() {
        if (list == kWatchlist) _inWatch = now; else _inFav = now;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SizedBox(width: 136, height: 40);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(
        tooltip: 'Share',
        icon: const Icon(Icons.ios_share, color: Colors.white),
        onPressed: _share,
      ),
      IconButton(
        tooltip: 'Watchlist',
        icon: Icon(_inWatch ? Icons.bookmark_added : Icons.bookmark_add_outlined,
            color: _inWatch ? kAccent : Colors.white),
        onPressed: () => _toggle(kWatchlist),
      ),
      IconButton(
        tooltip: 'Favourite',
        icon: Icon(_inFav ? Icons.favorite : Icons.favorite_border,
            color: _inFav ? kAccent : Colors.white),
        onPressed: () => _toggle(kFavorite),
      ),
      IconButton(
        tooltip: 'Add to collection',
        icon: const Icon(Icons.playlist_add, color: Colors.white),
        onPressed: () => showAddToCollection(context, widget.refBuilder()),
      ),
    ]);
  }

  Future<void> _share() async {
    final ref = widget.refBuilder();
    await Clipboard.setData(ClipboardData(
      text: '${ref.title} — on StreamVerse: https://streamverse-pied-phi.vercel.app',
    ));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Link copied to clipboard')),
      );
    }
  }
}

/// Poster card for a saved item.
class MediaRefCard extends StatelessWidget {
  final MediaRef ref;
  final double width;
  const MediaRefCard({super.key, required this.ref, this.width = 132});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => openMediaRef(context, ref),
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: ref.posterUrl != null && ref.posterUrl!.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: ref.posterUrl!,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => Container(
                            color: kSurfaceAlt, child: const Icon(Icons.movie, color: kMuted)),
                      )
                    : Container(color: kSurfaceAlt, child: const Icon(Icons.movie, color: kMuted)),
              ),
            ),
            const SizedBox(height: 6),
            Text(ref.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, height: 1.2, color: Colors.white)),
          ],
        ),
      ),
    );
  }
}
