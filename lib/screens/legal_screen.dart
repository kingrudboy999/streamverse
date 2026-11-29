import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme.dart';

/// Terms of Use, Privacy Policy, and DMCA / takedown information.
class LegalScreen extends StatelessWidget {
  final int initialTab;
  const LegalScreen({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: kBackground,
          title: const Text('Legal', style: TextStyle(fontWeight: FontWeight.w800)),
          bottom: const TabBar(
            indicatorColor: kAccent,
            labelColor: Colors.white,
            unselectedLabelColor: kMuted,
            tabs: [Tab(text: 'Terms'), Tab(text: 'Privacy'), Tab(text: 'DMCA')],
          ),
        ),
        body: const TabBarView(children: [_Terms(), _Privacy(), _Dmca()]),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final List<Widget> children;
  const _Section({required this.children});
  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(18),
        children: children,
      );
}

Widget _h(String t) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
    );

Widget _p(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(t, style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 13.5, height: 1.5)),
    );

class _Terms extends StatelessWidget {
  const _Terms();
  @override
  Widget build(BuildContext context) => _Section(children: [
        _h('Terms of Use'),
        _p('StreamVerse is a media discovery and playback app. By using it you agree '
            'to these terms. StreamVerse does not host copyrighted content: it plays '
            'and lets you download public-domain / openly-licensed titles, titles you '
            'connect via your own sources, and metadata (posters, trailers, "where to '
            'watch") for current releases.'),
        _h('Acceptable use'),
        _p('You agree not to use StreamVerse to infringe copyright, upload content you '
            'do not have the right to distribute, or connect sources that violate the '
            'rights of others. You are responsible for any source URL you add.'),
        _h('No warranty'),
        _p('The service is provided "as is", without warranty of any kind. Availability '
            'of third-party sources (Internet Archive, Wikimedia, Apple, etc.) is not '
            'guaranteed.'),
        _h('Changes'),
        _p('These terms may be updated. Continued use after changes constitutes acceptance.'),
      ]);
}

class _Privacy extends StatelessWidget {
  const _Privacy();
  @override
  Widget build(BuildContext context) => _Section(children: [
        _h('Privacy Policy'),
        _p('StreamVerse stores the minimum needed to run your account: your email and '
            'your lists (watchlist, favourites, continue-watching) via Supabase. '
            'Downloads and connected sources are stored locally on your device.'),
        _h('What we collect'),
        _p('• Account email and authentication (if you sign in).\n'
            '• Your saved lists and watch progress.\n'
            '• Basic, anonymous usage analytics to improve the app.'),
        _h('What we do not do'),
        _p('We do not sell your data. We do not track what you watch for advertising.'),
        _h('Your choices'),
        _p('You can sign out, clear local downloads, and request deletion of your '
            'account data at any time by contacting support.'),
      ]);
}

class _Dmca extends StatelessWidget {
  const _Dmca();
  @override
  Widget build(BuildContext context) => _Section(children: [
        _h('DMCA / Copyright Takedown'),
        _p('StreamVerse respects intellectual-property rights and does not host '
            'copyrighted films. Free, downloadable titles come from public-domain / '
            'openly-licensed sources (Internet Archive, Wikimedia Commons).'),
        _p('If you believe content accessible through StreamVerse infringes your '
            'copyright, send a notice including: your contact details, identification '
            'of the work, the exact title/URL in question, and a good-faith statement. '
            'We will review and remove or disable access to valid claims promptly.'),
        const SizedBox(height: 8),
        Center(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white, side: const BorderSide(color: kSurfaceAlt)),
            onPressed: () => launchUrl(
              Uri.parse('mailto:dmca@streamverse.app?subject=DMCA%20Takedown%20Notice'),
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(Icons.mail_outline, size: 18),
            label: const Text('Send a takedown notice'),
          ),
        ),
      ]);
}
