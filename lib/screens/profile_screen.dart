import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../auth/firebase_auth_service.dart';
import '../personalization.dart';
import '../theme.dart';
import 'admin_dashboard_screen.dart';
import 'admin_screen.dart';
import 'categories_screen.dart';
import 'collections_screen.dart';
import 'my_stuff_screen.dart';
import 'providers_screen.dart';
import 'settings_screen.dart';

/// Profile / account tab.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _svc = PersonalizationService();
  final _fb = FirebaseAuthService();

  @override
  void initState() {
    super.initState();
    // Restore a persisted Google session on cold start, then refresh.
    _fb.waitForUser().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = _fb.currentUser;
    final signedIn = _svc.isSignedIn || g != null;
    final displayName = g?.name.isNotEmpty == true
        ? g!.name
        : (g?.email ?? _svc.email ?? 'Signed in');
    final subtitle = g != null
        ? (g.email.isNotEmpty ? g.email : 'Google account')
        : (signedIn ? 'StreamVerse account' : 'Not signed in');
    return Scaffold(
      appBar: AppBar(backgroundColor: kBackground, title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: kAccent,
                backgroundImage: (g?.photo.isNotEmpty ?? false)
                    ? CachedNetworkImageProvider(g!.photo)
                    : null,
                child: (g?.photo.isNotEmpty ?? false)
                    ? null
                    : Icon(signedIn ? Icons.person : Icons.person_outline,
                        color: Colors.white, size: 32),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(signedIn ? displayName : 'Guest',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: const TextStyle(color: kMuted, fontSize: 13)),
                    if (g != null) ...[
                      const SizedBox(height: 2),
                      Text('UID: ${g.uid}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: kMuted, fontSize: 10.5)),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (!signedIn)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: kAccent, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MyStuffScreen()),
                );
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.login),
              label: const Text('Sign in / Create account'),
            ),
          _tile(Icons.category_outlined, 'Categories', 'Browse movies by genre',
              () => _open(const CategoriesScreen())),
          _tile(Icons.collections_bookmark_outlined, 'My Stuff', 'Watchlist, favourites & continue watching',
              () => _open(const MyStuffScreen())),
          _tile(Icons.video_library_outlined, 'Collections', 'Your custom lists of movies, shows & anime',
              () => _open(const CollectionsScreen())),
          _tile(Icons.cloud_upload_outlined, 'My Library', 'Upload & manage your own content',
              () => _open(const AdminScreen())),
          _tile(Icons.admin_panel_settings_outlined, 'Admin Dashboard',
              'Content management, moderation & insights',
              () => _open(const AdminDashboardScreen())),
          _tile(Icons.hub_outlined, 'Connected Providers', 'See every connected source',
              () => _open(const ProvidersScreen())),
          _tile(Icons.settings_outlined, 'Settings', 'Account, legal & app info',
              () => _open(const SettingsScreen())),
          if (signedIn)
            _tile(Icons.logout, 'Sign out', null, () async {
              await _svc.signOut();
              await _fb.signOut();
              if (mounted) setState(() {});
            }),
          const SizedBox(height: 20),
          const Text(
            'StreamVerse — stream & download free, legal public-domain titles; '
            'discover current movies, TV & anime with where-to-watch.',
            style: TextStyle(color: kMuted, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) setState(() {});
  }

  Widget _tile(IconData icon, String title, String? subtitle, VoidCallback onTap) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
      child: ListTile(
        leading: Icon(icon, color: kAccent),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: subtitle == null ? null : Text(subtitle, style: const TextStyle(color: kMuted, fontSize: 12)),
        trailing: const Icon(Icons.chevron_right, color: kMuted),
        onTap: onTap,
      ),
    );
  }
}
