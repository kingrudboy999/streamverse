import 'package:flutter/material.dart';

import '../personalization.dart';
import '../theme.dart';
import '../widgets/personalization_widgets.dart';

/// Account + personal lists (Watchlist, Favourites). Signs the user in if needed.
class MyStuffScreen extends StatefulWidget {
  const MyStuffScreen({super.key});

  @override
  State<MyStuffScreen> createState() => _MyStuffScreenState();
}

class _MyStuffScreenState extends State<MyStuffScreen> {
  final _svc = PersonalizationService();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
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
    if (!_svc.isSignedIn) return _authScaffold();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: kBackground,
          title: const Text('My Stuff'),
          actions: [
            IconButton(
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout),
              onPressed: () async { await _svc.signOut(); setState(() {}); },
            ),
          ],
          bottom: const TabBar(
            indicatorColor: kAccent,
            tabs: [Tab(text: 'Watchlist'), Tab(text: 'Favourites')],
          ),
        ),
        body: TabBarView(children: [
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
