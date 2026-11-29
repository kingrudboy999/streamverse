import 'package:flutter/foundation.dart';

/// Tracks "Remind Me" toggles for unreleased movies. Session-scoped (in-memory)
/// so it works identically on web and mobile with no extra dependencies.
class Reminders {
  Reminders._();
  static final Reminders instance = Reminders._();

  final ValueNotifier<Set<int>> ids = ValueNotifier<Set<int>>(<int>{});

  bool has(int id) => ids.value.contains(id);

  void toggle(int id) {
    final next = Set<int>.from(ids.value);
    if (!next.add(id)) next.remove(id);
    ids.value = next;
  }
}
