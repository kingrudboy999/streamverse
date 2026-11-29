import 'package:flutter/material.dart';

import '../catalog.dart';
import '../services/archive_service.dart';
import '../theme.dart';
import '../widgets/content_row.dart';
import '../widgets/featured_banner.dart';
import 'search_screen.dart';

/// Landing screen: hero banner plus a stack of browse rows.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final service = ArchiveService();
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
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          FeaturedBanner(service: service),
          const SizedBox(height: 8),
          for (final category in kCategories)
            ContentRow(
              title: category.title,
              query: category.query,
              sort: category.sort,
              service: service,
            ),
          const _Footer(),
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
        'All titles are sourced from the Internet Archive and are in the public '
        'domain or openly licensed — free to stream and download.',
        style: TextStyle(color: kMuted, fontSize: 12, height: 1.4),
      ),
    );
  }
}
