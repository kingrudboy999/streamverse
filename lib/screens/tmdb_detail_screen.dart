import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../free_movies/free_movie.dart';
import '../reminders.dart';
import '../theme.dart';
import '../tmdb.dart';
import '../widgets/trailer/trailer.dart';
import 'free_movie_detail_screen.dart';

/// Detail for a worldwide (TMDB) movie: release status + countdown, trailer
/// preview, "Remind Me" for unreleased titles, and — for released titles — a
/// free public-domain MP4 if one exists, else official watch providers.
class TmdbDetailScreen extends StatefulWidget {
  final TmdbMovie movie;
  const TmdbDetailScreen({super.key, required this.movie});

  @override
  State<TmdbDetailScreen> createState() => _TmdbDetailScreenState();
}

class _TmdbDetailScreenState extends State<TmdbDetailScreen> {
  final _tmdb = TmdbService();
  final _catalog = FreeMoviesCatalog();

  String? _trailer;
  bool _loadingTrailer = false;

  List<FreeMovie>? _pdMatches; // null = not checked yet
  bool _checkingPd = false;
  WatchProviders? _providers;

  TmdbMovie get m => widget.movie;

  @override
  void initState() {
    super.initState();
    if (m.isReleased) _checkPublicDomain();
  }

  Future<void> _playTrailer() async {
    setState(() => _loadingTrailer = true);
    try {
      _trailer ??= await _tmdb.trailerKey(m.id);
    } catch (_) {}
    if (!mounted) return;
    setState(() => _loadingTrailer = false);
    if (_trailer != null) {
      await showTrailer(context, _trailer!, m.title);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No trailer available for this title yet.')),
      );
    }
  }

  Future<void> _checkPublicDomain() async {
    setState(() => _checkingPd = true);
    try {
      final matches = await _catalog.searchArchive(m.title, rows: 4);
      // Prefer titles whose name closely matches (avoid unrelated hits).
      final want = _norm(m.title);
      final good = matches
          .where((x) => _norm(x.title).contains(want) || want.contains(_norm(x.title)))
          .toList();
      WatchProviders? providers;
      if (good.isEmpty) {
        try {
          providers = await _tmdb.watchProviders(m.id);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _pdMatches = good;
        _providers = providers;
        _checkingPd = false;
      });
    } catch (_) {
      if (mounted) setState(() => _checkingPd = false);
    }
  }

  String _norm(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');

  @override
  Widget build(BuildContext context) {
    final released = m.isReleased;
    final backdrop = m.backdropUrl() ?? m.posterUrl();
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            backgroundColor: kBackground,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  if (backdrop != null)
                    CachedNetworkImage(
                      imageUrl: backdrop,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(color: kSurfaceAlt),
                      errorWidget: (_, __, ___) => Container(color: kSurfaceAlt),
                    )
                  else
                    Container(color: kSurfaceAlt),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black87, kBackground],
                        stops: [0.2, 0.85, 1.0],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.title,
                      style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.1)),
                  const SizedBox(height: 10),
                  _statusBanner(released),
                  const SizedBox(height: 18),
                  _actions(released),
                  if (m.overview != null) ...[
                    const SizedBox(height: 24),
                    const Text('Overview',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white)),
                    const SizedBox(height: 8),
                    Text(m.overview!,
                        style: const TextStyle(
                            color: Color(0xFFCCCCCC), fontSize: 14, height: 1.5)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusBanner(bool released) {
    if (released) {
      return Row(
        children: [
          _badge('RELEASED', kAccent),
          const SizedBox(width: 10),
          if (m.formattedReleaseDate != null)
            Text(m.formattedReleaseDate!,
                style: const TextStyle(color: kMuted, fontSize: 13)),
          if (m.voteAverage != null && m.voteAverage! > 0) ...[
            const SizedBox(width: 10),
            const Icon(Icons.star, color: Colors.amber, size: 15),
            const SizedBox(width: 3),
            Text(m.voteAverage!.toStringAsFixed(1),
                style: const TextStyle(color: Colors.white, fontSize: 13)),
          ],
        ],
      );
    }
    final days = m.daysUntilRelease;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAccent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kAccent.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _badge('NOT YET OUT', kAccent2),
          const SizedBox(height: 8),
          Text(
            m.formattedReleaseDate != null
                ? 'Available on: ${m.formattedReleaseDate}'
                : 'Release date to be announced',
            style: const TextStyle(
                color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
          ),
          if (m.formattedReleaseDate != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                days <= 0 ? 'Releasing today' : 'In $days day${days == 1 ? '' : 's'}',
                style: const TextStyle(color: kMuted, fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }

  Widget _actions(bool released) {
    if (!released) {
      return Column(
        children: [
          Row(children: [
            Expanded(child: _trailerButton(primary: true)),
            const SizedBox(width: 12),
            Expanded(
              child: ValueListenableBuilder<Set<int>>(
                valueListenable: Reminders.instance.ids,
                builder: (_, set, __) {
                  final on = set.contains(m.id);
                  return FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: on ? kAccent : kSurfaceAlt,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () {
                      Reminders.instance.toggle(m.id);
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(on
                            ? 'Reminder removed'
                            : "We'll remind you when it's out"),
                      ));
                    },
                    icon: Icon(on ? Icons.notifications_active : Icons.notifications_none),
                    label: Text(on ? 'Reminder on' : 'Remind Me'),
                  );
                },
              ),
            ),
          ]),
        ],
      );
    }

    // Released.
    if (_checkingPd) {
      return Row(children: [
        Expanded(child: _trailerButton(primary: false)),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: kSurfaceAlt,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: null,
            icon: const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
            label: const Text('Checking…'),
          ),
        ),
      ]);
    }

    final pd = _pdMatches;
    if (pd != null && pd.isNotEmpty) {
      return Row(children: [
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 15),
            ),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => FreeMovieDetailScreen(movie: pd.first),
            )),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Watch & Download MP4',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
        const SizedBox(width: 12),
        _iconButton(Icons.movie_outlined, 'Trailer', _playTrailer),
      ]);
    }

    // Released but not public-domain: trailer + providers / where-to-watch.
    final providers = _providers;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(child: _trailerButton(primary: true)),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: kSurfaceAlt,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _whereToWatch,
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Where to watch'),
            ),
          ),
        ]),
        if (providers != null && providers.providers.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Streaming on: ${providers.providers.take(6).join(', ')}',
              style: const TextStyle(color: kMuted, fontSize: 12.5)),
        ],
      ],
    );
  }

  Widget _trailerButton({required bool primary}) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: primary ? Colors.white : kSurfaceAlt,
        foregroundColor: primary ? Colors.black : Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 15),
      ),
      onPressed: _loadingTrailer ? null : _playTrailer,
      icon: _loadingTrailer
          ? SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: primary ? Colors.black : Colors.white))
          : const Icon(Icons.play_circle_outline),
      label: const Text('Watch Trailer', style: TextStyle(fontWeight: FontWeight.w700)),
    );
  }

  Widget _iconButton(IconData icon, String label, VoidCallback onTap) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: kSurfaceAlt,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 16),
      ),
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }

  Future<void> _whereToWatch() async {
    final link = _providers?.link ??
        'https://www.themoviedb.org/movie/${m.id}/watch';
    await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
  }

  Widget _badge(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(text,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6)),
      );
}
