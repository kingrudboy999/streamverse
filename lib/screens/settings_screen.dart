import 'package:flutter/material.dart';

import '../data_saver.dart';
import '../personalization.dart';
import '../push.dart';
import '../theme.dart';
import 'legal_screen.dart';

/// Account & app settings: password reset, legal, and app info.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _svc = PersonalizationService();
  final _push = PushService();
  bool _pushBusy = false;
  bool _pushOn = false;

  Future<void> _enablePush() async {
    setState(() => _pushBusy = true);
    final r = await _push.enable();
    if (!mounted) return;
    setState(() {
      _pushBusy = false;
      _pushOn = r.ok;
    });
    _snack(r.message);
  }

  Future<void> _testPush() async {
    setState(() => _pushBusy = true);
    final msg = await _push.sendTest();
    if (!mounted) return;
    setState(() => _pushBusy = false);
    _snack(msg);
  }

  Future<void> _resetPassword() async {
    final email = _svc.email;
    if (email == null) {
      _snack('Sign in first to reset your password.');
      return;
    }
    try {
      await _svc.resetPassword(email);
      _snack('Password reset email sent to $email.');
    } catch (_) {
      _snack('Could not send reset email. Try again later.');
    }
  }

  void _snack(String m) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kBackground,
        title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _sectionLabel('Playback'),
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
            child: ValueListenableBuilder<bool>(
              valueListenable: DataSaver.instance.enabled,
              builder: (_, on, __) => SwitchListTile(
                secondary: const Icon(Icons.data_saver_on, color: kAccent),
                activeColor: kAccent,
                title: const Text('Data saver',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text("Don't auto-play banner previews",
                    style: TextStyle(color: kMuted, fontSize: 12)),
                value: on,
                onChanged: (v) => DataSaver.instance.setEnabled(v),
              ),
            ),
          ),
          const SizedBox(height: 18),
          _sectionLabel('Notifications'),
          _tile(
            _pushOn ? Icons.notifications_active : Icons.notifications_none,
            _pushOn ? 'Push notifications enabled' : 'Enable push notifications',
            _pushBusy
                ? 'Working…'
                : (_pushOn
                    ? 'This device will receive alerts'
                    : 'Get alerts for downloads & new episodes'),
            _pushBusy ? null : _enablePush,
          ),
          if (_pushOn)
            _tile(Icons.send, 'Send a test notification',
                'Delivers a real push to this device', _pushBusy ? null : _testPush),
          const SizedBox(height: 18),
          _sectionLabel('Account'),
          _tile(Icons.lock_reset, 'Reset password',
              'Send a reset link to your email', _resetPassword),
          const SizedBox(height: 18),
          _sectionLabel('Legal'),
          _tile(Icons.description_outlined, 'Terms of Use', null,
              () => _openLegal(0)),
          _tile(Icons.privacy_tip_outlined, 'Privacy Policy', null,
              () => _openLegal(1)),
          _tile(Icons.copyright_outlined, 'DMCA / Takedown', null,
              () => _openLegal(2)),
          const SizedBox(height: 18),
          _sectionLabel('About'),
          _tile(Icons.info_outline, 'StreamVerse', 'Version 1.0', null),
          const SizedBox(height: 16),
          const Text(
            'StreamVerse plays & downloads public-domain and openly-licensed titles, '
            'your own connected sources, and shows where to watch current releases. '
            'It hosts no copyrighted media.',
            style: TextStyle(color: kMuted, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }

  void _openLegal(int tab) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => LegalScreen(initialTab: tab)),
      );

  Widget _sectionLabel(String t) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 6),
        child: Text(t,
            style: const TextStyle(
                color: kMuted, fontSize: 12.5, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
      );

  Widget _tile(IconData icon, String title, String? subtitle, VoidCallback? onTap) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
      child: ListTile(
        leading: Icon(icon, color: kAccent),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: subtitle == null
            ? null
            : Text(subtitle, style: const TextStyle(color: kMuted, fontSize: 12)),
        trailing: onTap == null ? null : const Icon(Icons.chevron_right, color: kMuted),
        onTap: onTap,
      ),
    );
  }
}
