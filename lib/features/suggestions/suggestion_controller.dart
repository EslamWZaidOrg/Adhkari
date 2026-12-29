import 'dart:convert';

import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/share_today/share_pick.dart';
import 'package:adhkari/features/suggestions/rotation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where the order of the notifications of this phone is kept.
const rotationKey = 'suggestion';

/// Where "another one" is kept, with the day or weekly picture it belongs to.
const shareTodayKey = 'share_today';

/// What the home screen offers now: the weekly picture or the one of the day.
final shareMomentProvider = Provider<({ShareSlot? slot, String day})>((ref) {
  final now = ref.watch(nowProvider);
  final settings = ref.watch(settingsProvider);
  final slot = shareSlotAt(now, settings);
  // A weekly picture belongs to the calendar day.
  return (slot: slot, day: slot == null ? settings.dayKeyAt(now) : dayKey(now));
});

/// The record of the card on the home screen, which the welcome card shows
/// too. Null when the content has nothing to offer.
final suggestionProvider = AsyncNotifierProvider<SuggestionController, Dhikr?>(
  SuggestionController.new,
);

class SuggestionController extends AsyncNotifier<Dhikr?> {
  int _step = 0;

  @override
  Future<Dhikr?> build() async {
    final db = ref.watch(databaseProvider);
    ref.watch(contentProvider);
    final moment = ref.watch(shareMomentProvider);
    // Gives every phone its own order of the dhikr notifications.
    if (Rotation.parse(await db.readValue(rotationKey)) == null) {
      final seed = ref.read(clockProvider)().microsecondsSinceEpoch;
      await db.writeValue(
        rotationKey,
        Rotation(seed: seed & 0x7fffffff).encode(),
      );
    }
    _step = _storedStep(await db.readValue(shareTodayKey), _name(moment));
    return _pick(moment);
  }

  /// What a new opening of the app shows.
  Future<Dhikr?> enter() => future;

  Future<Dhikr?> next() async {
    await future;
    final moment = ref.read(shareMomentProvider);
    _step++;
    final dhikr = _pick(moment);
    state = AsyncData(dhikr);
    await ref
        .read(databaseProvider)
        .writeValue(
          shareTodayKey,
          jsonEncode({'for': _name(moment), 'step': _step}),
        );
    return dhikr;
  }

  Dhikr? _pick(({ShareSlot? slot, String day}) moment) {
    final content = ref.read(contentProvider);
    return switch (moment.slot) {
      final slot? => weeklyShare(
        content,
        slot,
        parseDayKey(moment.day),
        step: _step,
      ),
      null => dailyShare(dailySharePool(content), moment.day, step: _step),
    };
  }

  static String _name(({ShareSlot? slot, String day}) moment) =>
      '${moment.slot?.name ?? 'day'}:${moment.day}';

  static int _storedStep(String? stored, String name) {
    if (stored == null) return 0;
    try {
      final json = jsonDecode(stored) as Map<String, dynamic>;
      return json['for'] == name ? json['step'] as int : 0;
    } on Object {
      return 0;
    }
  }
}
