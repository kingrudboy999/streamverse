import 'package:flutter/material.dart';

import '../personalization.dart';
import '../theme.dart';

/// Bottom sheet to add/remove a title from the user's custom collections.
Future<void> showAddToCollection(BuildContext context, MediaRef ref) async {
  final personal = PersonalizationService();
  if (!personal.isSignedIn) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Sign in to use collections.'),
    ));
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: kSurface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => _AddToCollectionSheet(ref: ref),
  );
}

class _AddToCollectionSheet extends StatefulWidget {
  final MediaRef ref;
  const _AddToCollectionSheet({required this.ref});

  @override
  State<_AddToCollectionSheet> createState() => _AddToCollectionSheetState();
}

class _AddToCollectionSheetState extends State<_AddToCollectionSheet> {
  final _collections = CollectionsService();
  final _personal = PersonalizationService();
  final _newCtrl = TextEditingController();

  List<Collection> _items = const [];
  final Set<String> _member = {}; // collection ids containing this ref
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _newCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final cols = await _collections.list();
      final member = <String>{};
      for (final c in cols) {
        if (await _personal.contains(c.listKey, widget.ref.refId)) {
          member.add(c.id);
        }
      }
      if (!mounted) return;
      setState(() {
        _items = cols;
        _member
          ..clear()
          ..addAll(member);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggle(Collection c) async {
    setState(() => _busy = true);
    try {
      final nowIn = await _personal.toggle(c.listKey, widget.ref);
      setState(() {
        if (nowIn) {
          _member.add(c.id);
        } else {
          _member.remove(c.id);
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createAndAdd() async {
    final name = _newCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() => _busy = true);
    try {
      final c = await _collections.create(name);
      await _personal.toggle(c.listKey, widget.ref);
      _newCtrl.clear();
      if (!mounted) return;
      setState(() {
        _items = [c, ..._items];
        _member.add(c.id);
        _busy = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text('Add to collection',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator(color: kAccent)),
              )
            else ...[
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final c in _items)
                      CheckboxListTile(
                        value: _member.contains(c.id),
                        onChanged: _busy ? null : (_) => _toggle(c),
                        activeColor: kAccent,
                        title: Text(c.name, style: const TextStyle(color: Colors.white)),
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                    if (_items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        child: Text('No collections yet — create one below.',
                            style: TextStyle(color: kMuted, fontSize: 13)),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _newCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: 'New collection name',
                          filled: true,
                          fillColor: kSurfaceAlt,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onSubmitted: (_) => _createAndAdd(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: kAccent,
                          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16)),
                      onPressed: _busy ? null : _createAndAdd,
                      child: const Text('Create'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
