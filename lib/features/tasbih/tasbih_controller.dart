import 'dart:convert';

import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class TasbihState {
  const TasbihState({this.count = 0, this.target});

  final int count;
  final int? target;

  bool get reached => target != null && count >= target!;
}

final tasbihProvider = AsyncNotifierProvider<TasbihController, TasbihState>(
  TasbihController.new,
);

final tasbihLogProvider = StreamProvider<List<TasbihEntry>>(
  (ref) => ref.watch(databaseProvider).watchTasbihLog(),
);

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
          jsonEncode({'count': next.count, 'target': next.target}),
        );
  }

  Future<void> count() async {
    final now = state.value;
    if (now == null) return;
    await _save(TasbihState(count: now.count + 1, target: now.target));
  }

  Future<void> undo() async {
    final now = state.value;
    if (now == null || now.count == 0) return;
    await _save(TasbihState(count: now.count - 1, target: now.target));
  }

  Future<void> setTarget(int? target) =>
      _save(TasbihState(count: state.value?.count ?? 0, target: target));

  /// Moves the current count to the log and starts from zero.
  Future<void> finish() async {
    final now = state.value;
    if (now == null || now.count == 0) return;
    await ref
        .read(databaseProvider)
        .addTasbih(ref.read(clockProvider)(), now.count, now.target);
    await _save(TasbihState(target: now.target));
  }
}
