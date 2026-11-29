import 'package:flutter/material.dart';

import '../catalog.dart';
import '../itunes.dart';
import '../library.dart';
import '../services/archive_service.dart';
import '../theme.dart';
import '../widgets/content_row.dart';
import '../widgets/current_widgets.dart';
import '../widgets/library_row.dart';
import 'admin_screen.dart';
import 'search_screen.dart';

/// Landing screen: a current-movies hero + rows (Apple feeds) on top, then the
/// free, downloadable public-domain library below.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final archive = ArchiveService();
    final itunes = ItunesService();
    final library = LibraryService();
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Row(
          children: const [
            Icon(Icons.play_circle_fill, color: kAccent, size: 26),
            SizedBox(width: 8),
            Text(
              'StreamVerse',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 20,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black54, Colors.transparent],
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search, size: 26),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SearchScreen()),
            ),
          ),
          IconButton(
            tooltip: 'My Library (upload)',
            icon: const Icon(Icons.cloud_upload_outlined, size: 24),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AdminScreen()),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          CurrentBanner(service: itunes),
          const SizedBox(height: 8),
          LibraryRow(service: library),
          for (final c in kCurrentCategories)
            CurrentRow(title: c.title, genre: c.genre, service: itunes),
          const _SectionHeader(
            'Free to Stream & Download',
            'Public-domain classics — watch and download, no account needed',
          ),
          for (final category in kCategories)
            ContentRow(
              title: category.title,
              query: category.query,
              sort: category.sort,
              service: archive,
            ),
          const _Footer(),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  const _SectionHeader(this.title, this.subtitle);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 1, color: kSurfaceAlt),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.download_for_offline, color: kAccent, size: 22),
              const SizedBox(width: 8),
              Text(title,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
            ],
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: kMuted, fontSize: 12.5)),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 20, 16, 40),
      child: Text(
        'Current movies are provided by Apple iTunes (trailers + where to watch). '
        'Downloadable titles come from the Internet Archive and are public-domain '
        'or openly licensed. StreamVerse hosts no copyrighted media.',
        style: TextStyle(color: kMuted, fontSize: 12, height: 1.4),
      ),
    );
  }
}
