import 'dart:convert';

import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class TasbihState {
  const TasbihState({this.count = 0, this.target, this.dhikr});

  final int count;
  final int? target;

  /// The id of the dhikr being counted, from a preset. The content may no
  /// longer have it.
  final String? dhikr;

  bool get reached => target != null && count >= target!;

  TasbihState withCount(int count) =>
      TasbihState(count: count, target: target, dhikr: dhikr);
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

class TasbihController extends AsyncNotifier<TasbihState> {
  static const storageKey = 'tasbih';
  static const maxTarget = 100000;

  @override
  Future<TasbihState> build() async {
    final stored = await ref.watch(databaseProvider).readValue(storageKey);
    if (stored == null) return const TasbihState();
    try {
      final json = jsonDecode(stored) as Map<String, dynamic>;
      return TasbihState(
        count: json['count'] as int,
        target: json['target'] as int?,
        dhikr: json['dhikr'] is String ? json['dhikr'] as String : null,
      );
    } on Object {
      return const TasbihState();
    }
  }

  Future<void> _save(TasbihState next) {
    state = AsyncData(next);
    return ref
        .read(databaseProvider)
        .writeValue(
          storageKey,
          jsonEncode({
            'count': next.count,
            'target': next.target,
            'dhikr': ?next.dhikr,
          }),
        );
  }

  Future<void> count() async {
    final now = state.value;
    if (now == null) return;
    await _save(now.withCount(now.count + 1));
  }

  Future<void> undo() async {
    final now = state.value;
    if (now == null || now.count == 0) return;
    await _save(now.withCount(now.count - 1));
  }

  Future<void> setTarget(int? target) => _save(
    TasbihState(
      count: state.value?.count ?? 0,
      target: target,
      dhikr: state.value?.dhikr,
    ),
  );

  /// Counts [dhikr] from zero toward its number of repeats. A count in
  /// progress goes to the log first.
  Future<void> choose(Dhikr dhikr) async {
    await finish();
    await _save(TasbihState(target: dhikr.repeat, dhikr: dhikr.id));
  }

  /// Takes the text away, with the target that came with it. The count stays.
  Future<void> removePreset() =>
      _save(TasbihState(count: state.value?.count ?? 0));

  /// Moves the current count to the log and starts from zero.
  Future<void> finish() async {
    final now = state.value;
    if (now == null || now.count == 0) return;
    final db = ref.read(databaseProvider);
    final time = ref.read(clockProvider)();
    // Zero first: a second tap during the writes must not log the count again.
    final saved = _save(TasbihState(target: now.target, dhikr: now.dhikr));
    await db.addTasbih(time, now.count, now.target);
    await saved;
  }
}
