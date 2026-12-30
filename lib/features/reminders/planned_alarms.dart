import 'package:flutter/services.dart';

/// What is already scheduled, remembered between two starts of the app. The
/// plugin rewrites its whole list for every notification, so scheduling
/// hundreds again at each start would hold up the screen. The other side is
/// PlannedAlarms.kt, which leaves out what Android no longer has.
class PlannedAlarms {
  const PlannedAlarms();

  static const _channel = MethodChannel('adhkari/alarms');

  /// Empty when it is not known, so that everything is scheduled again.
  Future<Map<int, String>> load() async {
    try {
      final stored = await _channel.invokeMapMethod<String, String>('load');
      return {
        for (final MapEntry(:key, :value) in (stored ?? const {}).entries)
          ?int.tryParse(key): value,
      };
    } on Exception {
      return {};
    }
  }

  Future<void> save(Map<int, String> planned) async {
    try {
      await _channel.invokeMethod<void>('save', {
        for (final MapEntry(:key, :value) in planned.entries) '$key': value,
      });
    } on Exception {
      // Then the next start schedules everything again.
    }
  }
}

/// A short mark of [text] that stays the same from one start to the next, which
/// `String.hashCode` does not promise (32-bit FNV-1a).
String markOf(String text) {
  var hash = 0x811c9dc5;
  for (final unit in text.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16);
}
