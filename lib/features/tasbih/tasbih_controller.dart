import 'dart:convert';
import 'dart:math';

import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The beads of the string, and the counts of one round.
const tasbihRound = 33;

/// The dhikrs that stand as buttons under the beads, by the id of their record.
const tasbihButtonIds = [
  'hadith-10948-1',
  'hadith-10948-2',
  'hadith-10948-3',
  'hadith-3567',
  'hadith-10947-1',
  'hadith-5516',
  // The longest, last: alone it has a whole line.
  'hadith-65086',
];

enum TasbihMode { rounds, target, open }

/// How many of the beads have been passed after [count], toward [goal] if there
/// is one. Toward a goal a bead is passed only when all of its share is counted.
int tasbihBeads(int count, int? goal) {
  if (goal != null) return min(tasbihRound, count * tasbihRound ~/ goal);
  // The last bead of a round stays passed until the next round begins.
  return count == 0 ? 0 : (count - 1) % tasbihRound + 1;
}

class TasbihState {
  const TasbihState({
    this.counts = const {},
    this.done = const {},
    this.dhikr,
    this.mode = TasbihMode.rounds,
    this.target,
    this.repeat,
    this.day,
    this.at,
  });

  /// The count in progress of each dhikr, by id. '' is counting without one.
  final Map<String, int> counts;

  /// What was finished and logged today of each dhikr.
  final Map<String, int> done;

  /// The id of the dhikr being counted. The content may no longer have it.
  final String? dhikr;

  /// The way of counting that the user chose, and the number of their own.
  final TasbihMode mode;
  final int? target;

  /// The number of repeats of a preset from the list, which stands in for the
  /// choice of the user while that preset is counted.
  final int? repeat;

  /// The day of [counts] and [done], and the time of the last count.
  final String? day;
  final DateTime? at;

  int get count => counts[dhikr ?? ''] ?? 0;

  int? get goal => repeat ?? (mode == TasbihMode.target ? target : null);

  TasbihMode get shownMode => repeat != null ? TasbihMode.target : mode;

  bool get reached => goal != null && count >= goal!;

  int get beads => tasbihBeads(count, goal);

  int today(String id) => (counts[id] ?? 0) + (done[id] ?? 0);

  TasbihState copyWith({
    Map<String, int>? counts,
    Map<String, int>? done,
    TasbihMode? mode,
    int? target,
    String? day,
    DateTime? at,
  }) => TasbihState(
    counts: counts ?? this.counts,
    done: done ?? this.done,
    dhikr: dhikr,
    mode: mode ?? this.mode,
    target: target ?? this.target,
    repeat: repeat,
    day: day ?? this.day,
    at: at ?? this.at,
  );

  TasbihState withCount(int count) =>
      copyWith(counts: {...counts, dhikr ?? '': count});

  /// Another dhikr, or none for null. Each keeps its own count.
  TasbihState choosing(String? dhikr, {int? repeat}) => TasbihState(
    counts: counts,
    done: done,
    dhikr: dhikr,
    mode: mode,
    target: target,
    repeat: repeat,
    day: day,
    at: at,
  );

  Map<String, Object?> toJson() => {
    'count': count,
    'target': target,
    'dhikr': ?dhikr,
    'counts': counts,
    'done': done,
    'mode': mode.name,
    'repeat': ?repeat,
    'day': ?day,
    'at': ?at?.toIso8601String(),
  };

  /// Also reads what earlier versions stored: a count, a target and a dhikr.
  static TasbihState fromJson(Map<String, dynamic> json) {
    final dhikr = json['dhikr'] is String ? json['dhikr'] as String : null;
    final target = json['target'] as int?;
    Map<String, int> numbers(Object? value) => {
      if (value is Map)
        for (final MapEntry(:key, :value) in value.entries)
          if (key is String && value is int) key: value,
    };
    return TasbihState(
      counts: json['counts'] == null
          ? {dhikr ?? '': json['count'] as int}
          : numbers(json['counts']),
      done: numbers(json['done']),
      dhikr: dhikr,
      mode:
          TasbihMode.values.asNameMap()[json['mode']] ??
          (target == null ? TasbihMode.rounds : TasbihMode.target),
      target: target,
      repeat: json['repeat'] as int?,
      day: json['day'] as String?,
      at: DateTime.tryParse(json['at'] as String? ?? ''),
    );
  }
}

final tasbihProvider = AsyncNotifierProvider<TasbihController, TasbihState>(
  TasbihController.new,
);

final tasbihLogProvider = StreamProvider<List<TasbihEntry>>(
  (ref) => ref.watch(databaseProvider).watchTasbihLog(),
);

/// The longest text offered as a preset, in letters.
const tasbihPresetMaxLetters = 120;

/// Short adhkar that the content itself says are repeated, one for each text,
/// the shortest first.
List<Dhikr> tasbihPresets(ContentLibrary content) {
  int length(Dhikr dhikr) =>
      normalizeForSearch(dhikr.text).replaceAll(' ', '').length;
  final seen = <String>{};
  final presets = [
    for (final dhikr in content.adhkar)
      if (dhikr.isCounted &&
          dhikr.repeat > 1 &&
          dhikr.repeat <= TasbihController.maxTarget &&
          length(dhikr) <= tasbihPresetMaxLetters &&
          seen.add(normalizeForSearch(dhikr.text)))
        dhikr,
  ];
  // Keeps the order of the content for texts of the same length.
  mergeSort(presets, compare: (a, b) => length(a).compareTo(length(b)));
  return presets;
}

/// Under which id [dhikr] is counted: a preset with the words of a button is
/// the same tasbih as that button.
String tasbihCountId(ContentLibrary content, Dhikr dhikr) {
  final words = normalizeForSearch(dhikr.text);
  for (final id in tasbihButtonIds) {
    final button = content.byId(id);
    if (button != null && normalizeForSearch(button.text) == words) return id;
  }
  return dhikr.id;
}

class TasbihController extends AsyncNotifier<TasbihState> {
  static const storageKey = 'tasbih';
  static const maxTarget = 100000;

  /// What "start over" put away, until it is taken back.
  ({TasbihState before, Future<int> entry})? _reset;

  @override
  Future<TasbihState> build() async {
    // A new day starts from zero.
    ref.watch(todayProvider);
    final stored = await ref.watch(databaseProvider).readValue(storageKey);
    if (stored == null) return const TasbihState();
    try {
      return _rolled(
        TasbihState.fromJson(jsonDecode(stored) as Map<String, dynamic>),
      );
    } on Object {
      return const TasbihState();
    }
  }

  /// [state] as of today: counts left from an earlier day go to the log under
  /// the time they were made.
  TasbihState _rolled(TasbihState state) {
    final now = ref.read(clockProvider)();
    final today = ref.read(settingsProvider).dayKeyAt(now);
    if (state.day == today) return state;
    if (state.day == null) return state.copyWith(day: today);
    _reset = null;
    final db = ref.read(databaseProvider);
    for (final MapEntry(key: id, value: count) in state.counts.entries) {
      if (count == 0) continue;
      final goal = id == (state.dhikr ?? '') ? state.goal : null;
      db.addTasbih(state.at ?? now, count, goal).ignore();
    }
    return state.copyWith(counts: {}, done: {}, day: today);
  }

  TasbihState? get _now {
    final value = state.value;
    return value == null ? null : _rolled(value);
  }

  Future<void> _save(TasbihState next) {
    state = AsyncData(next);
    return ref
        .read(databaseProvider)
        .writeValue(storageKey, jsonEncode(next.toJson()));
  }

  Future<void> count() async {
    final now = _now;
    if (now == null) return;
    await _save(
      now.withCount(now.count + 1).copyWith(at: ref.read(clockProvider)()),
    );
  }

  /// Whether [undo] would bring back a count of [dhikr] that was started over.
  bool canRestore(String? dhikr) =>
      _reset != null && _reset!.before.dhikr == dhikr;

  /// Takes one back, or right after "start over" brings the count back.
  Future<void> undo() async {
    final now = _now;
    if (now == null) return;
    if (now.count > 0) return _save(now.withCount(now.count - 1));
    final reset = _reset;
    if (reset == null || !canRestore(now.dhikr)) return;
    _reset = null;
    final db = ref.read(databaseProvider);
    final saved = _save(
      now.copyWith(counts: reset.before.counts, done: reset.before.done),
    );
    await db.removeTasbih(await reset.entry);
    await saved;
  }

  /// A number of the user's own, or rounds again for null.
  Future<void> setTarget(int? target) async {
    final now = _now;
    if (now == null) return;
    await _save(
      now
          .choosing(now.dhikr)
          .copyWith(
            mode: target == null ? TasbihMode.rounds : TasbihMode.target,
            target: target,
          ),
    );
  }

  Future<void> setMode(TasbihMode mode) async {
    final now = _now;
    if (now == null) return;
    await _save(now.choosing(now.dhikr).copyWith(mode: mode));
  }

  /// Counts the dhikr [id] from where it was left. [repeat] is the number that
  /// a preset of the list comes with.
  Future<void> choose(String id, {int? repeat}) async {
    final now = _now;
    if (now == null) return;
    await _save(now.choosing(id, repeat: repeat));
  }

  /// Counts without a text again.
  Future<void> removePreset() async {
    final now = _now;
    if (now == null) return;
    await _save(now.choosing(null));
  }

  /// Moves the current count to the log and starts from zero.
  Future<void> finish() async {
    final now = _now;
    if (now == null || now.count == 0) return;
    final db = ref.read(databaseProvider);
    final time = ref.read(clockProvider)();
    final id = now.dhikr ?? '';
    final entry = db.addTasbih(time, now.count, now.goal);
    _reset = (before: now, entry: entry);
    // Zero at once: a second tap during the writes must not log it again.
    final saved = _save(
      now
          .withCount(0)
          .copyWith(done: {...now.done, id: (now.done[id] ?? 0) + now.count}),
    );
    await entry;
    await saved;
  }
}
