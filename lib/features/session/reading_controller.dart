import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/wird_planner.dart';
import 'package:adhkari/features/session/session_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Counting and moving through a reading. What is read, and where its steps are
/// stored, is left to the subclasses.
abstract class ReadingController extends AsyncNotifier<SessionState> {
  DateTime? _lastCountAt;

  // Captured in build() so that a write that is still running when the screen
  // closes can finish.
  late AppDatabase db;
  late DateTime Function() clock;

  @override
  Future<SessionState> build() {
    db = ref.read(databaseProvider);
    clock = ref.read(clockProvider);
    // Read once: a reading keeps its day even if midnight passes meanwhile.
    return open(ref.read(settingsProvider).dayKeyAt(clock()));
  }

  /// The reading of [day] as it is opened.
  Future<SessionState> open(String day) => load(day);

  /// The reading of [day] as it is stored.
  Future<SessionState> load(String day);

  /// Stores the position of [state] and, after a change of an item, that item.
  Future<void> store(SessionState state, SessionItem? changed);

  /// Forgets the counts of [day].
  Future<void> clear(String day);

  /// Puts the loaded [items] at the dhikr that was last shown.
  SessionState resume(SessionState state, String? currentId) {
    final saved = state.items.indexWhere((i) => i.dhikr.id == currentId);
    final at = saved < 0 ? state : state.copyWith(index: saved);
    if (at.items.isEmpty || !at.hasOpenItems) {
      return at.copyWith(finished: true);
    }
    // The app may have been closed right after an item was completed.
    return at.current.isOpen ? at : at.advance();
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
    await apply(next, item);
  }

  Future<void> undo() async {
    final before = state.requireValue;
    final next = before.undo();
    if (identical(next, before)) return;
    _lastCountAt = null;
    await apply(next, next.current);
  }

  Future<void> skip() async {
    final before = state.requireValue;
    // Nothing is left to skip while browsing a finished wird.
    if (!before.hasOpenItems) return this.next();
    final next = before.skip();
    _lastCountAt = null;
    await apply(next, next.items[before.index]);
  }

  Future<void> next() async {
    _lastCountAt = null;
    await apply(state.requireValue.forward(), null);
  }

  /// Shows the dhikr at [index] and stores the position.
  Future<void> goTo(int index) async {
    final before = state.requireValue;
    if (index == before.index && !before.finished) return;
    _lastCountAt = null;
    await apply(before.goTo(index), null);
  }

  /// Opens the reading at one dhikr of it.
  Future<void> openAt(String id) async {
    if (!ref.mounted) return;
    final at = state.requireValue.items.indexWhere((i) => i.dhikr.id == id);
    if (at >= 0) await goTo(at);
  }

  Future<void> previous() async {
    _lastCountAt = null;
    await apply(state.requireValue.previous(), null);
  }

  Future<void> reopenSkipped() async {
    final before = state.requireValue;
    final next = before.reopenSkipped();
    state = AsyncData(next);
    for (final item in before.items.where((i) => i.skipped)) {
      await store(next, item.copyWith(skipped: false));
    }
  }

  Future<void> restart() async {
    final day = state.requireValue.day;
    await clear(day);
    _lastCountAt = null;
    await reload(day);
  }

  Future<void> reload(String day) async {
    if (!ref.mounted) return;
    final loaded = await load(day);
    if (ref.mounted) state = AsyncData(loaded);
  }

  Future<void> apply(SessionState next, SessionItem? changed) {
    state = AsyncData(next);
    return store(next, changed);
  }

  void _learnPace(int words) {
    final now = clock();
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
