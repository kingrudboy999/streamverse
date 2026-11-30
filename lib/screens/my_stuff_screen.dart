import 'package:flutter/material.dart';

import 'package:cached_network_image/cached_network_image.dart';

import '../auth/firebase_auth_service.dart';
import '../personalization.dart';
import '../theme.dart';
import '../widgets/personalization_widgets.dart';
import 'player_screen.dart';

/// Account + personal lists (Watchlist, Favourites). Signs the user in if needed.
class MyStuffScreen extends StatefulWidget {
  const MyStuffScreen({super.key});

  @override
  State<MyStuffScreen> createState() => _MyStuffScreenState();
}

class _MyStuffScreenState extends State<MyStuffScreen> {
  final _svc = PersonalizationService();
  final _fb = FirebaseAuthService();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _message;

  bool get _signedIn => _svc.isSignedIn || _fb.isSignedIn;

  @override
  void initState() {
    super.initState();
    // Restore any persisted Firebase (Google) session, then refresh.
    _fb.waitForUser().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _googleSignIn() async {
    setState(() { _busy = true; _message = null; });
    try {
      await _fb.signInWithGoogle();
    } catch (e) {
      _message = e.toString();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOutAll() async {
    await _svc.signOut();
    await _fb.signOut();
    if (mounted) setState(() {});
  }

  Future<void> _auth(bool signUp) async {
    setState(() { _busy = true; _message = null; });
    try {
      if (signUp) {
        await _svc.signUp(_email.text.trim(), _password.text);
      } else {
        await _svc.signIn(_email.text.trim(), _password.text);
      }
      if (!_svc.isSignedIn) _message = 'Check your email to confirm, then sign in.';
    } catch (e) {
      _message = e.toString();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_signedIn) return _authScaffold();
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: kBackground,
          title: const Text('My Stuff'),
          actions: [
            IconButton(
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout),
              onPressed: _signOutAll,
            ),
          ],
          bottom: const TabBar(
            indicatorColor: kAccent,
            isScrollable: true,
            tabs: [Tab(text: 'Continue'), Tab(text: 'Watchlist'), Tab(text: 'Favourites')],
          ),
        ),
        body: TabBarView(children: [
          _continueList(),
          _list(kWatchlist, 'Your watchlist is empty. Tap the 🔖 on any title to add it.'),
          _list(kFavorite, 'No favourites yet. Tap the ❤ on any title to add it.'),
        ]),
      ),
    );
  }

  Widget _list(String list, String emptyMsg) {
    return FutureBuilder<List<MediaRef>>(
      future: _svc.listOf(list),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data ?? const [];
        if (items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(emptyMsg, textAlign: TextAlign.center, style: const TextStyle(color: kMuted)),
            ),
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 150,
            childAspectRatio: 0.58,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: items.length,
          itemBuilder: (_, i) => MediaRefCard(ref: items[i], width: double.infinity),
        );
      },
    );
  }

  Widget _continueList() {
    return FutureBuilder<List<ContinueItem>>(
      future: _svc.continueWatching(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data ?? const [];
        if (items.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text('Nothing in progress. Start watching something and it shows up here.',
                  textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final c = items[i];
            return InkWell(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PlayerScreen(
                  url: c.playUrl,
                  title: c.title,
                  downloadLink: c.downloadUrl,
                  track: true,
                  trackKind: c.kind,
                  trackPoster: c.posterUrl,
                ),
              )),
              child: Container(
                decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
                child: Column(
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.horizontal(left: Radius.circular(10)),
                          child: SizedBox(
                            width: 80, height: 70,
                            child: c.posterUrl != null && c.posterUrl!.isNotEmpty
                                ? CachedNetworkImage(imageUrl: c.posterUrl!, fit: BoxFit.cover,
                                    errorWidget: (_, __, ___) => Container(color: kSurfaceAlt))
                                : Container(color: kSurfaceAlt),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(c.title,
                              maxLines: 2, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: Icon(Icons.play_circle_fill, color: kAccent),
                        ),
                      ],
                    ),
                    LinearProgressIndicator(
                      value: c.fraction,
                      minHeight: 3,
                      backgroundColor: kSurfaceAlt,
                      valueColor: const AlwaysStoppedAnimation(kAccent),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _authScaffold() {
    return Scaffold(
      appBar: AppBar(backgroundColor: kBackground, title: const Text('Sign in')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            const Text('Your account', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('Sign in (or create an account) to use Watchlist, Favourites and Continue Watching.',
                style: TextStyle(color: kMuted, fontSize: 13)),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _busy ? null : _googleSignIn,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF1F1F1F),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: const _GoogleGlyph(),
              label: const Text('Continue with Google',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 16),
            Row(children: const [
              Expanded(child: Divider(color: kSurfaceAlt)),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: Text('or', style: TextStyle(color: kMuted)),
              ),
              Expanded(child: Divider(color: kSurfaceAlt)),
            ]),
            const SizedBox(height: 16),
            _field(_email, 'Email', keyboard: TextInputType.emailAddress),
            const SizedBox(height: 12),
            _field(_password, 'Password (min 6 chars)', obscure: true),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(child: FilledButton(
                onPressed: _busy ? null : () => _auth(false),
                style: FilledButton.styleFrom(backgroundColor: kAccent, padding: const EdgeInsets.symmetric(vertical: 14)),
                child: const Text('Sign In'))),
              const SizedBox(width: 12),
              Expanded(child: FilledButton(
                onPressed: _busy ? null : () => _auth(true),
                style: FilledButton.styleFrom(backgroundColor: kSurfaceAlt, padding: const EdgeInsets.symmetric(vertical: 14)),
                child: const Text('Create Account'))),
            ]),
            if (_busy) const Padding(padding: EdgeInsets.only(top: 16), child: LinearProgressIndicator(minHeight: 2)),
            if (_message != null)
              Padding(padding: const EdgeInsets.only(top: 14), child: Text(_message!, style: const TextStyle(color: kMuted))),
          ],
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String label, {bool obscure = false, TextInputType? keyboard}) {
    return TextField(
      controller: c,
      obscureText: obscure,
      keyboardType: keyboard,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: kMuted),
        filled: true,
        fillColor: kSurface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
      ),
    );
  }
}

/// Minimal multi-colour Google "G" mark (no network asset needed).
class _GoogleGlyph extends StatelessWidget {
  const _GoogleGlyph();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 20,
      height: 20,
      child: Center(
        child: Text(
          'G',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF4285F4),
            height: 1.0,
            shadows: const [
              Shadow(color: Color(0xFFEA4335), offset: Offset(0.6, 0.6)),
              Shadow(color: Color(0xFF34A853), offset: Offset(-0.6, 0.6)),
              Shadow(color: Color(0xFFFBBC05), offset: Offset(0.6, -0.6)),
            ],
          ),
        ),
      ),
    );
  }
}
