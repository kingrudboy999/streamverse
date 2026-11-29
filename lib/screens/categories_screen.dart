import 'package:flutter/material.dart';

import '../categories.dart';
import '../theme.dart';
import 'genre_browse_screen.dart';

/// Browse movies by category / genre.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final cols = width >= 1000 ? 4 : width >= 680 ? 3 : 2;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kBackground,
        title: const Text('Categories', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(14),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          childAspectRatio: 1.7,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: kMovieCategories.length,
        itemBuilder: (context, i) {
          final c = kMovieCategories[i];
          return _CategoryTile(category: c);
        },
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final MovieCategory category;
  const _CategoryTile({required this.category});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => GenreBrowseScreen(category: category)),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [kSurfaceAlt, kAccentSoft.withValues(alpha: 0.55)],
          ),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(category.icon, color: Colors.white, size: 26),
            Text(category.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}
