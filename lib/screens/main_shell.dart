import 'package:flutter/material.dart';

import '../theme.dart';
import 'detail_screen.dart';
import 'downloads_screen.dart';
import 'free_movies_screen.dart';
import 'home_screen.dart';
import 'my_stuff_screen.dart';
import 'profile_screen.dart';

/// Premium app shell: persistent bottom navigation (mobile-first, adapts to
/// wide screens) wrapping the main sections.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // Open a shared deep link (/?a=<archiveId>) once the shell is mounted.
    final id = Uri.base.queryParameters['a'];
    if (id != null && id.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => DetailScreen(identifier: id)),
        );
      });
    }
  }

  // Rebuilt per-visit for the dynamic tabs (watchlist/downloads/profile reflect
  // the latest state); Home is kept persistent via the const instance.
  Widget _screenFor(int i) {
    switch (i) {
      case 0:
        return const HomeScreen();
      case 1:
        return const FreeMoviesScreen();
      case 2:
        return const DownloadsScreen();
      case 3:
        return const MyStuffScreen();
      default:
        return const ProfileScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 900;
    final body = _screenFor(_index);

    final destinations = const [
      NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
      NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'Discover'),
      NavigationDestination(icon: Icon(Icons.download_outlined), selectedIcon: Icon(Icons.download), label: 'Downloads'),
      NavigationDestination(icon: Icon(Icons.bookmark_outline), selectedIcon: Icon(Icons.bookmark), label: 'Watchlist'),
      NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
    ];

    if (wide) {
      // Tablet / desktop: side rail instead of a bottom bar.
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              backgroundColor: kSurface,
              indicatorColor: kAccent.withValues(alpha: 0.25),
              labelType: NavigationRailLabelType.all,
              destinations: const [
                NavigationRailDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: Text('Home')),
                NavigationRailDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: Text('Discover')),
                NavigationRailDestination(icon: Icon(Icons.download_outlined), selectedIcon: Icon(Icons.download), label: Text('Downloads')),
                NavigationRailDestination(icon: Icon(Icons.bookmark_outline), selectedIcon: Icon(Icons.bookmark), label: Text('Watchlist')),
                NavigationRailDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: Text('Profile')),
              ],
            ),
            const VerticalDivider(width: 1, color: kSurfaceAlt),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: NavigationBar(
        backgroundColor: kSurface,
        indicatorColor: kAccent.withValues(alpha: 0.28),
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: destinations,
      ),
    );
  }
}
