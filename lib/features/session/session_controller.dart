import 'dart:convert';

import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/sync.dart';
import 'package:adhkari/core/wird_planner.dart';
import 'package:adhkari/features/session/reading_controller.dart';
import 'package:adhkari/features/session/session_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final sessionProvider = AsyncNotifierProvider.autoDispose
    .family<SessionController, SessionState, WirdKind>(SessionController.new);

class SessionController extends ReadingController {
  SessionController(this.kind);

  final WirdKind kind;
  late Future<void> Function() _sync;

  @override
  Future<SessionState> build() {
    _sync = ref.read(syncProvider);
    return super.build();
  }

  @override
  Future<SessionState> open(String day) async {
    final loaded = await load(day);
    // These are read after each prayer, so a finished reading starts over.
    if (kind == WirdKind.afterPrayer &&
        loaded.finished &&
        loaded.completeCount > 0) {
      await clear(day);
      return load(day);
    }
    return loaded;
  }

  @override
  Future<SessionState> load(String day) async {
    final wird = ref.read(contentProvider).of(kind);
    final session = await db.session(day, kind);
    final counts = {for (final c in await db.countsOf(day, kind)) c.dhikrId: c};
    final ids = selectedIdsOf(session);
    var chosen = [
      for (final d in wird)
        if (ids == null || ids.contains(d.id)) d,
    ];
    // The selection can be stale after a content update.
    if (chosen.isEmpty) chosen = wird;

    final items = [
      for (final d in chosen)
        SessionItem(
          d,
          count: (counts[d.id]?.count ?? 0).clamp(0, d.repeat),
          skipped: counts[d.id]?.skipped ?? false,
        ),
    ];
    return resume(
      SessionState(
        kind: kind,
        day: day,
        items: items,
        minutes: session?.minutes,
      ),
      session?.currentId,
    );
  }

  /// A time limit that leaves the dhikr out is lifted first; the counts are
  /// kept.
  @override
  Future<void> openAt(String id) async {
    if (!state.requireValue.items.any((i) => i.dhikr.id == id)) {
      await limitTo(null);
    }
    await super.openAt(id);
  }

  /// Limits the wird to [minutes], or restores the full wird with null. Counts
  /// that were already made are kept.
  Future<void> limitTo(int? minutes) async {
    final day = state.requireValue.day;
    final ids = minutes == null
        ? null
        : [
            for (final d in selectForTime(
              ref.read(contentProvider).of(kind),
              Duration(minutes: minutes),
              ref.read(settingsProvider).secondsPerWord,
            ))
              d.id,
          ];
    await db.saveSelection(day, kind, minutes: minutes, ids: ids);
    await reload(day);
  }

  @override
  Future<void> clear(String day) => db.restart(day, kind);

  @override
  Future<void> store(SessionState state, SessionItem? changed) async {
    final currentId = state.current.dhikr.id;
    if (changed == null) {
      await db.savePosition(state.day, kind, currentId);
    } else {
      await db.saveStep(
        day: state.day,
        kind: kind,
        dhikrId: changed.dhikr.id,
        count: changed.count,
        skipped: changed.skipped,
        currentId: currentId,
      );
    }
    // Only a change of an item can finish a wird, not looking through it.
    if (changed != null && !state.hasOpenItems && state.completeCount > 0) {
      await db.markCompleted(state.day, kind, clock());
      await _sync();
    }
  }
}

Set<String>? selectedIdsOf(Session? session) {
  final stored = session?.selectedIds;
  if (stored == null) return null;
  return (jsonDecode(stored) as List).cast<String>().toSet();
}

class WirdProgress {
  const WirdProgress({
    required this.done,
    required this.total,
    required this.started,
    required this.completed,
    this.adhkar = const [],
  });

  final int done;
  final int total;
  final bool started;
  final bool completed;

  /// What is read today: fewer than the whole wird after a short time was
  /// chosen.
  final List<Dhikr> adhkar;

  static WirdProgress of(
    ContentLibrary content,
    WirdKind kind,
    List<Session> sessions,
    List<Count> counts,
  ) {
    final session = sessions.where((s) => s.kind == kind.category).firstOrNull;
    final ids = selectedIdsOf(session);
    final wird = [
      for (final d in content.of(kind))
        if (ids == null || ids.contains(d.id)) d,
    ];
    final byId = {
      for (final c in counts)
        if (c.kind == kind.category) c.dhikrId: c,
    };
    return WirdProgress(
      done: wird.where((d) => (byId[d.id]?.count ?? 0) >= d.repeat).length,
      total: wird.length,
      started: byId.values.any((c) => c.count > 0 || c.skipped),
      completed: session?.completedAt != null,
      adhkar: wird,
    );
  }
}

final _sessionsTodayProvider = StreamProvider<List<Session>>(
  (ref) =>
      ref.watch(databaseProvider).watchSessionsOn(ref.watch(todayProvider)),
);

final _countsTodayProvider = StreamProvider<List<Count>>(
  (ref) => ref.watch(databaseProvider).watchCountsOn(ref.watch(todayProvider)),
);

/// Today's counts of a wird by dhikr, for the cards of its list.
final wirdCountsProvider = Provider.family<Map<String, int>, WirdKind>(
  (ref, kind) => {
    for (final c in ref.watch(_countsTodayProvider).value ?? const <Count>[])
      if (c.kind == kind.category) c.dhikrId: c.count,
  },
);

/// Progress of today's wird, or null while it is loading.
final wirdProgressProvider = Provider.family<WirdProgress?, WirdKind>((
  ref,
  kind,
) {
  final sessions = ref.watch(_sessionsTodayProvider).value;
  final counts = ref.watch(_countsTodayProvider).value;
  if (sessions == null || counts == null) return null;
  return WirdProgress.of(ref.watch(contentProvider), kind, sessions, counts);
});
