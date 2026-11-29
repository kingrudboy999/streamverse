import 'package:flutter/material.dart';

import '../personalization.dart';
import '../theme.dart';
import '../widgets/personalization_widgets.dart';

/// Lists the user's custom collections with create / rename / delete.
class CollectionsScreen extends StatefulWidget {
  const CollectionsScreen({super.key});

  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  final _svc = CollectionsService();
  late Future<List<Collection>> _future;

  @override
  void initState() {
    super.initState();
    _future = _svc.list();
  }

  void _reload() => setState(() => _future = _svc.list());

  Future<void> _create() async {
    final name = await _nameDialog('New collection');
    if (name == null || name.isEmpty) return;
    try {
      await _svc.create(name);
      _reload();
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _rename(Collection c) async {
    final name = await _nameDialog('Rename collection', initial: c.name);
    if (name == null || name.isEmpty) return;
    await _svc.rename(c.id, name);
    _reload();
  }

  Future<void> _delete(Collection c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        title: Text('Delete "${c.name}"?', style: const TextStyle(color: Colors.white)),
        content: const Text('This removes the collection and its saved items.',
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
      await _svc.delete(c.id);
      _reload();
    }
  }

  Future<String?> _nameDialog(String title, {String initial = ''}) {
    final ctrl = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        title: Text(title, style: const TextStyle(color: Colors.white)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'e.g. Weekend Watchlist',
            filled: true,
            fillColor: kSurfaceAlt,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAccent),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    if (!_svc.isSignedIn) {
      return Scaffold(
        appBar: AppBar(backgroundColor: kBackground, title: const Text('Collections')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Text('Sign in to create and sync your collections.',
                textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kBackground,
        title: const Text('Collections', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kAccent,
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: const Text('New'),
      ),
      body: FutureBuilder<List<Collection>>(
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
                child: Text('No collections yet. Tap "New", or use the + on any title.',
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
              return Container(
                decoration: BoxDecoration(color: kSurface, borderRadius: BorderRadius.circular(10)),
                child: ListTile(
                  leading: const Icon(Icons.video_library_outlined, color: kAccent),
                  title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => CollectionDetailScreen(collection: c)),
                  ),
                  trailing: PopupMenuButton<String>(
                    color: kSurface,
                    icon: const Icon(Icons.more_vert, color: kMuted),
                    onSelected: (v) => v == 'rename' ? _rename(c) : _delete(c),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'rename', child: Text('Rename')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Grid of the titles saved inside one collection.
class CollectionDetailScreen extends StatefulWidget {
  final Collection collection;
  const CollectionDetailScreen({super.key, required this.collection});

  @override
  State<CollectionDetailScreen> createState() => _CollectionDetailScreenState();
}

class _CollectionDetailScreenState extends State<CollectionDetailScreen> {
  final _personal = PersonalizationService();
  late Future<List<MediaRef>> _future;

  @override
  void initState() {
    super.initState();
    _future = _personal.listOf(widget.collection.listKey);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final cols = width >= 1100 ? 6 : width >= 800 ? 5 : width >= 560 ? 4 : 3;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kBackground,
        title: Text(widget.collection.name, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: FutureBuilder<List<MediaRef>>(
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
                child: Text('This collection is empty. Add titles with the + button on any movie.',
                    textAlign: TextAlign.center, style: TextStyle(color: kMuted)),
              ),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              childAspectRatio: 0.56,
              crossAxisSpacing: 10,
              mainAxisSpacing: 14,
            ),
            itemCount: items.length,
            itemBuilder: (_, i) => MediaRefCard(ref: items[i], width: double.infinity),
          );
        },
      ),
    );
  }
}
