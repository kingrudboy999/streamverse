import 'package:flutter/material.dart';

import '../admin.dart';
import '../library.dart';
import '../push.dart';
import '../theme.dart';
import 'admin_screen.dart';

/// Role-based admin dashboard: content management, moderation, insights.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _admin = AdminService();
  bool _loading = true;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final a = await _admin.isAdmin();
    if (mounted) setState(() { _isAdmin = a; _loading = false; });
  }

  Future<void> _claim() async {
    setState(() => _loading = true);
    final ok = await _admin.claimAdmin();
    if (!mounted) return;
    if (ok) {
      setState(() { _isAdmin = true; _loading = false; });
    } else {
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Admin is already assigned to another account.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: kBackground,
        body: Center(child: CircularProgressIndicator(color: kAccent)),
      );
    }
    if (!_admin.isSignedIn) {
      return Scaffold(
        appBar: AppBar(backgroundColor: kBackground, title: const Text('Admin')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Text('Sign in with your admin account to continue.',
                textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
          ),
        ),
      );
    }
    if (!_isAdmin) {
      return Scaffold(
        appBar: AppBar(backgroundColor: kBackground, title: const Text('Admin')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.admin_panel_settings_outlined, color: kMuted, size: 56),
                const SizedBox(height: 16),
                const Text('This account is not an administrator.',
                    textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: kAccent),
                  onPressed: _claim,
                  icon: const Icon(Icons.verified_user),
                  label: const Text('Claim admin access'),
                ),
                const SizedBox(height: 8),
                const Text('(Only works if no admin exists yet.)',
                    style: TextStyle(color: kMuted, fontSize: 11.5)),
              ],
            ),
          ),
        ),
      );
    }

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: kBackground,
          title: const Text('Admin Dashboard', style: TextStyle(fontWeight: FontWeight.w800)),
          bottom: const TabBar(
            isScrollable: true,
            indicatorColor: kAccent,
            labelColor: Colors.white,
            unselectedLabelColor: kMuted,
            tabs: [Tab(text: 'Content'), Tab(text: 'Moderation'), Tab(text: 'Insights'), Tab(text: 'Notify')],
          ),
        ),
        body: const TabBarView(
          children: [_ContentTab(), _ModerationTab(), _InsightsTab(), _NotifyTab()],
        ),
      ),
    );
  }
}

/// Compose + send a real push broadcast to every registered device.
class _NotifyTab extends StatefulWidget {
  const _NotifyTab();
  @override
  State<_NotifyTab> createState() => _NotifyTabState();
}

class _NotifyTabState extends State<_NotifyTab> {
  final _admin = AdminService();
  final _push = PushService();
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _link = TextEditingController(text: '/');
  final _image = TextEditingController();
  String _category = 'announcement';
  bool _busy = false;
  String? _result;

  static const _categories = [
    'announcement', 'maintenance', 'promo', 'movies', 'anime', 'new_episode', 'new_season', 'news'
  ];

  @override
  void dispose() {
    _title.dispose(); _body.dispose(); _link.dispose(); _image.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_title.text.trim().isEmpty) { setState(() => _result = 'Enter a title.'); return; }
    setState(() { _busy = true; _result = null; });
    final msg = await _admin.broadcast(
      title: _title.text.trim(),
      body: _body.text.trim().isEmpty ? null : _body.text.trim(),
      link: _link.text.trim().isEmpty ? null : _link.text.trim(),
      image: _image.text.trim().isEmpty ? null : _image.text.trim(),
      category: _category,
    );
    if (mounted) setState(() { _busy = false; _result = msg; });
  }

  Future<void> _test() async {
    setState(() { _busy = true; _result = null; });
    final msg = await _push.sendTest();
    if (mounted) setState(() { _busy = false; _result = msg; });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Broadcast a notification',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
        const SizedBox(height: 4),
        const Text('Sends a real FCM push to every registered device, respecting each '
            'user\'s category / promo preferences and quiet hours. Invalid tokens are cleaned up.',
            style: TextStyle(color: kMuted, fontSize: 12.5)),
        const SizedBox(height: 16),
        _field(_title, 'Title'),
        const SizedBox(height: 10),
        _field(_body, 'Message', maxLines: 3),
        const SizedBox(height: 10),
        _field(_link, 'Deep link (e.g. /?a=<id> or /)'),
        const SizedBox(height: 10),
        _field(_image, 'Image URL (optional)'),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _category,
          dropdownColor: kSurface,
          decoration: _dec('Category'),
          items: _categories
              .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(color: Colors.white))))
              .toList(),
          onChanged: (v) => setState(() => _category = v ?? 'announcement'),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: kAccent, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _busy ? null : _send,
              icon: _busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.campaign),
              label: const Text('Send to all devices', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : _test,
            icon: const Icon(Icons.send, size: 18),
            label: const Text('Test to me'),
          ),
        ]),
        if (_result != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
            child: Text(_result!, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ],
    );
  }

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: kMuted),
        filled: true,
        fillColor: kSurface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
      );

  Widget _field(TextEditingController c, String label, {int maxLines = 1}) => TextField(
        controller: c,
        maxLines: maxLines,
        style: const TextStyle(color: Colors.white),
        decoration: _dec(label),
      );
}

class _ContentTab extends StatefulWidget {
  const _ContentTab();
  @override
  State<_ContentTab> createState() => _ContentTabState();
}

class _ContentTabState extends State<_ContentTab> {
  final _lib = LibraryService();
  late Future<List<LibraryMovie>> _future;

  @override
  void initState() {
    super.initState();
    _future = _lib.list();
  }

  void _reload() => setState(() => _future = _lib.list());

  Future<void> _edit(LibraryMovie m) async {
    final title = TextEditingController(text: m.title);
    final year = TextEditingController(text: m.year?.toString() ?? '');
    final genre = TextEditingController(text: m.genre ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text('Edit title', style: TextStyle(color: Colors.white)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          _field(title, 'Title'),
          const SizedBox(height: 8),
          _field(year, 'Year'),
          const SizedBox(height: 8),
          _field(genre, 'Genre'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _lib.updateMovie(m.id,
          title: title.text.trim(),
          year: int.tryParse(year.text.trim()),
          genre: genre.text.trim());
      _reload();
    }
  }

  Future<void> _delete(LibraryMovie m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        title: Text('Delete "${m.title}"?', style: const TextStyle(color: Colors.white)),
        content: const Text('Removes it (and any episodes) from the catalogue.',
            style: TextStyle(color: kMuted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _lib.deleteMovie(m.id);
      _reload();
    }
  }

  Widget _field(TextEditingController c, String hint) => TextField(
        controller: c,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: hint,
          filled: true,
          fillColor: kSurfaceAlt,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kAccent,
        onPressed: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminScreen()));
          _reload();
        },
        icon: const Icon(Icons.upload),
        label: const Text('Upload'),
      ),
      body: FutureBuilder<List<LibraryMovie>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: kAccent));
          }
          final items = snap.data ?? const [];
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text('No catalogue titles yet. Tap Upload to add one.',
                    textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final m = items[i];
              return Container(
                decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
                child: ListTile(
                  leading: Icon(m.isSeries ? Icons.live_tv : Icons.movie, color: kAccent),
                  title: Text(m.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    [if (m.year != null) '${m.year}', if (m.genre != null) m.genre!, m.isSeries ? 'Series' : 'Movie']
                        .join(' · '),
                    style: const TextStyle(color: kMuted, fontSize: 12),
                  ),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(icon: const Icon(Icons.edit, color: kMuted, size: 20), onPressed: () => _edit(m)),
                    IconButton(icon: const Icon(Icons.delete_outline, color: kMuted, size: 20), onPressed: () => _delete(m)),
                  ]),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _ModerationTab extends StatefulWidget {
  const _ModerationTab();
  @override
  State<_ModerationTab> createState() => _ModerationTabState();
}

class _ModerationTabState extends State<_ModerationTab> {
  final _admin = AdminService();
  late Future<List<ReportedReview>> _future;

  @override
  void initState() {
    super.initState();
    _future = _admin.reports();
  }

  void _reload() => setState(() => _future = _admin.reports());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ReportedReview>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: kAccent));
        }
        final items = snap.data ?? const [];
        if (items.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text('No reported reviews. All clear.',
                  textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final r = items[i];
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('by ${r.author ?? "user"}',
                      style: const TextStyle(color: kMuted, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(r.reviewBody ?? '(review deleted)',
                      style: const TextStyle(color: Colors.white, fontSize: 13.5)),
                  const SizedBox(height: 10),
                  Row(children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: kAccent, visualDensity: VisualDensity.compact),
                      onPressed: () async {
                        await _admin.deleteReview(r.reviewId);
                        await _admin.dismissReport(r.reportId);
                        _reload();
                      },
                      icon: const Icon(Icons.delete, size: 16),
                      label: const Text('Delete review'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white, side: const BorderSide(color: kSurfaceAlt)),
                      onPressed: () async {
                        await _admin.dismissReport(r.reportId);
                        _reload();
                      },
                      child: const Text('Dismiss'),
                    ),
                  ]),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _InsightsTab extends StatefulWidget {
  const _InsightsTab();
  @override
  State<_InsightsTab> createState() => _InsightsTabState();
}

class _InsightsTabState extends State<_InsightsTab> {
  final _admin = AdminService();
  late Future<AdminStats> _future;

  @override
  void initState() {
    super.initState();
    _future = _admin.stats();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AdminStats>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: kAccent));
        }
        final s = snap.data ?? const AdminStats();
        final cards = [
          ('Catalogue titles', s.movies, Icons.movie),
          ('Reviews', s.reviews, Icons.rate_review),
          ('Ratings', s.ratings, Icons.star),
          ('Open reports', s.reports, Icons.flag),
        ];
        return GridView.count(
          crossAxisCount: 2,
          padding: const EdgeInsets.all(16),
          childAspectRatio: 1.6,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          children: [
            for (final c in cards)
              Container(
                decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(c.$3, color: kAccent, size: 24),
                    Text('${c.$2}',
                        style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
                    Text(c.$1, style: const TextStyle(color: kMuted, fontSize: 12.5)),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
