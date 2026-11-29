import 'package:flutter/material.dart';

import '../personalization.dart';
import '../theme.dart';

/// In-app notification centre: list, mark read, clear.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _svc = NotificationsService();
  late Future<List<AppNotification>> _future;

  @override
  void initState() {
    super.initState();
    _future = _svc.list();
    _svc.markAllRead(); // opening the centre marks them read
  }

  void _reload() => setState(() => _future = _svc.list());

  IconData _icon(String? kind) {
    switch (kind) {
      case 'download':
        return Icons.download_done;
      case 'recommendation':
        return Icons.auto_awesome;
      case 'welcome':
        return Icons.celebration;
      default:
        return Icons.notifications;
    }
  }

  String _ago(DateTime? d) {
    if (d == null) return '';
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kBackground,
        title: const Text('Notifications', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Clear all',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: () async {
              await _svc.clearAll();
              _reload();
            },
          ),
        ],
      ),
      body: !_svc.isSignedIn
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text('Sign in to receive notifications.',
                    textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
              ),
            )
          : FutureBuilder<List<AppNotification>>(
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
                      child: Text("You're all caught up. Notifications about downloads "
                          'and recommendations will appear here.',
                          textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final n = items[i];
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(_icon(n.kind), color: kAccent, size: 22),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(n.title,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                                if (n.body != null && n.body!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(n.body!, style: const TextStyle(color: kMuted, fontSize: 12.5)),
                                ],
                                const SizedBox(height: 4),
                                Text(_ago(n.createdAt), style: const TextStyle(color: kMuted, fontSize: 11)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
