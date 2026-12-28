import 'dart:convert';

import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/sync.dart';
import 'package:adhkari/core/wird_planner.dart';
import 'package:adhkari/features/session/session_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final sessionProvider = AsyncNotifierProvider.autoDispose
    .family<SessionController, SessionState, WirdKind>(SessionController.new);

class SessionController extends AsyncNotifier<SessionState> {
  SessionController(this.kind);

  final WirdKind kind;
  DateTime? _lastCountAt;

  // Captured in build() so that a write that is still running when the screen
  // closes can finish.
  late AppDatabase _db;
  late DateTime Function() _clock;
  late Future<void> Function() _sync;

  @override
  Future<SessionState> build() async {
    _db = ref.read(databaseProvider);
    _clock = ref.read(clockProvider);
    _sync = ref.read(syncProvider);
    // Read once: a reading keeps its day even if midnight passes meanwhile.
    final day = ref.read(settingsProvider).dayKeyAt(_clock());
    final loaded = await _load(day);
    // These are read after each prayer, so a finished reading starts over.
    if (kind == WirdKind.afterPrayer &&
        loaded.finished &&
        loaded.completeCount > 0) {
      await _db.restart(day, kind);
      return _load(day);
    }
    return loaded;
  }

  Future<SessionState> _load(String day) async {
    final wird = ref.read(contentProvider).of(kind);
    final session = await _db.session(day, kind);
    final counts = {
      for (final c in await _db.countsOf(day, kind)) c.dhikrId: c,
    };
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
    final saved = items.indexWhere((i) => i.dhikr.id == session?.currentId);
    final state = SessionState(
      kind: kind,
      day: day,
      items: items,
      index: saved < 0 ? 0 : saved,
      minutes: session?.minutes,
    );
    if (!state.hasOpenItems) return state.copyWith(finished: true);
    // The app may have been closed right after an item was completed.
    return state.current.isOpen ? state : state.advance();
  }

  /// Adds one count and stores it at once.
  Future<void> count() async {
    final before = state.requireValue;
    var next = before.increment();
    if (identical(next, before)) return;

    final item = next.current;
    _learnPace(item.dhikr.words.length);
    if (item.isComplete && ref.read(settingsProvider).autoAdvance) {
      next = next.advance();
    }
    await _apply(next, item);
  }

  Future<void> undo() async {
    final before = state.requireValue;
    final next = before.undo();
    if (identical(next, before)) return;
    _lastCountAt = null;
    await _apply(next, next.current);
  }

  Future<void> skip() async {
    final before = state.requireValue;
    // Nothing is left to skip while browsing a finished wird.
    if (!before.hasOpenItems) return this.next();
    final next = before.skip();
    _lastCountAt = null;
    await _apply(next, next.items[before.index]);
  }

  Future<void> next() async {
    _lastCountAt = null;
    await _apply(state.requireValue.forward(), null);
  }

  /// Shows the dhikr at [index] and stores the position.
  Future<void> goTo(int index) async {
    final before = state.requireValue;
    if (index == before.index && !before.finished) return;
    _lastCountAt = null;
    await _apply(before.goTo(index), null);
  }

  /// Opens the reading at one dhikr of the wird. A time limit that leaves it
  /// out is lifted first; the counts are kept.
  Future<void> openAt(String id) async {
    bool isIt(SessionItem i) => i.dhikr.id == id;
    if (!state.requireValue.items.any(isIt)) await limitTo(null);
    if (!ref.mounted) return;
    final at = state.requireValue.items.indexWhere(isIt);
    if (at >= 0) await goTo(at);
  }

  Future<void> previous() async {
    _lastCountAt = null;
    await _apply(state.requireValue.previous(), null);
  }

  Future<void> reopenSkipped() async {
    final before = state.requireValue;
    final next = before.reopenSkipped();
    state = AsyncData(next);
    for (final item in before.items.where((i) => i.skipped)) {
      await _store(next, item.copyWith(skipped: false));
    }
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
    await _db.saveSelection(day, kind, minutes: minutes, ids: ids);
    await _reload(day);
  }

  Future<void> restart() async {
    final day = state.requireValue.day;
    await _db.restart(day, kind);
    _lastCountAt = null;
    await _reload(day);
  }

  Future<void> _reload(String day) async {
    if (!ref.mounted) return;
    final loaded = await _load(day);
    if (ref.mounted) state = AsyncData(loaded);
  }

  Future<void> _apply(SessionState next, SessionItem? changed) {
    state = AsyncData(next);
    return _store(next, changed);
  }

  Future<void> _store(SessionState next, SessionItem? changed) async {
    final currentId = next.current.dhikr.id;
    if (changed == null) {
      await _db.savePosition(next.day, kind, currentId);
    } else {
      await _db.saveStep(
        day: next.day,
        kind: kind,
        dhikrId: changed.dhikr.id,
        count: changed.count,
        skipped: changed.skipped,
        currentId: currentId,
      );
    }
    // Only a change of an item can finish a wird, not looking through it.
    if (changed != null && !next.hasOpenItems && next.completeCount > 0) {
      await _db.markCompleted(next.day, kind, _clock());
      await _sync();
    }
  }

  void _learnPace(int words) {
    final now = _clock();
    final last = _lastCountAt;
    _lastCountAt = now;
    if (last == null) return;
    final old = ref.read(settingsProvider).secondsPerWord;
    final pace = adaptPace(old, words, now.difference(last));
    if (pace == old) return;
    ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(secondsPerWord: pace));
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
  });

  final int done;
  final int total;
  final bool started;
  final bool completed;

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
