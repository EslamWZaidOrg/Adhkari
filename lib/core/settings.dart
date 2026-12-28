import 'dart:convert';

import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

class ReminderSetting {
  const ReminderSetting({required this.minute, this.enabled = false});

  final bool enabled;

  /// Minutes after midnight.
  final int minute;

  Map<String, dynamic> toJson() => {'enabled': enabled, 'minute': minute};
}

class AppSettings {
  const AppSettings({
    this.fontSize = 26,
    this.themeMode = ThemeMode.system,
    this.haptics = true,
    this.volumeCount = false,
    this.autoAdvance = true,
    this.easternDigits = true,
    this.seniorMode = false,
    this.bounds = const DayBounds(),
    this.reminders = defaultReminders,
    this.onboarded = false,
    this.secondsPerWord = defaultSecondsPerWord,
  });

  /// Unknown or damaged values fall back to the defaults.
  factory AppSettings.fromJson(Map<String, dynamic> json) {
    const defaults = AppSettings();
    T read<T>(String key, T fallback) =>
        json[key] is T ? json[key] as T : fallback;
    int minute(Object? value, int fallback) =>
        value is int && value >= 0 && value < 24 * 60 ? value : fallback;

    final bounds = DayBounds(
      morning: minute(json['morningStart'], defaults.bounds.morning),
      evening: minute(json['eveningStart'], defaults.bounds.evening),
      sleep: minute(json['sleepStart'], defaults.bounds.sleep),
    );
    final reminders = read<Map<String, dynamic>>('reminders', const {});
    return AppSettings(
      fontSize: read<num>(
        'fontSize',
        defaults.fontSize,
      ).toDouble().clamp(minFontSize, maxFontSize),
      themeMode:
          ThemeMode.values.asNameMap()[json['themeMode']] ?? defaults.themeMode,
      haptics: read('haptics', defaults.haptics),
      volumeCount: read('volumeCount', defaults.volumeCount),
      autoAdvance: read('autoAdvance', defaults.autoAdvance),
      easternDigits: read('easternDigits', defaults.easternDigits),
      seniorMode: read('seniorMode', defaults.seniorMode),
      bounds: bounds.isValid ? bounds : defaults.bounds,
      reminders: {
        for (final MapEntry(key: kind, value: fallback)
            in defaultReminders.entries)
          kind: switch (reminders[kind.category]) {
            {'enabled': final bool enabled, 'minute': final int m} =>
              ReminderSetting(
                enabled: enabled,
                minute: minute(m, fallback.minute),
              ),
            _ => fallback,
          },
      },
      onboarded: read('onboarded', defaults.onboarded),
      secondsPerWord: read<num>(
        'secondsPerWord',
        defaultSecondsPerWord,
      ).toDouble().clamp(0.1, 3.0),
    );
  }

  static const minFontSize = 20.0;
  static const maxFontSize = 44.0;
  static const seniorFontSize = 34.0;
  static const defaultSecondsPerWord = 0.6;
  static const defaultReminders = {
    WirdKind.morning: ReminderSetting(minute: 6 * 60),
    WirdKind.evening: ReminderSetting(minute: 17 * 60),
    WirdKind.sleep: ReminderSetting(minute: 22 * 60),
  };

  final double fontSize;
  final ThemeMode themeMode;
  final bool haptics;
  final bool volumeCount;
  final bool autoAdvance;
  final bool easternDigits;
  final bool seniorMode;
  final DayBounds bounds;
  final Map<WirdKind, ReminderSetting> reminders;
  final bool onboarded;

  /// Reading speed, learned on the device from the time between counts.
  final double secondsPerWord;

  double get readingFontSize =>
      seniorMode && fontSize < seniorFontSize ? seniorFontSize : fontSize;

  String number(int value) => formatNumber(value, eastern: easternDigits);

  AppSettings copyWith({
    double? fontSize,
    ThemeMode? themeMode,
    bool? haptics,
    bool? volumeCount,
    bool? autoAdvance,
    bool? easternDigits,
    bool? seniorMode,
    DayBounds? bounds,
    Map<WirdKind, ReminderSetting>? reminders,
    bool? onboarded,
    double? secondsPerWord,
  }) => AppSettings(
    fontSize: fontSize ?? this.fontSize,
    themeMode: themeMode ?? this.themeMode,
    haptics: haptics ?? this.haptics,
    volumeCount: volumeCount ?? this.volumeCount,
    autoAdvance: autoAdvance ?? this.autoAdvance,
    easternDigits: easternDigits ?? this.easternDigits,
    seniorMode: seniorMode ?? this.seniorMode,
    bounds: bounds ?? this.bounds,
    reminders: reminders ?? this.reminders,
    onboarded: onboarded ?? this.onboarded,
    secondsPerWord: secondsPerWord ?? this.secondsPerWord,
  );

  Map<String, dynamic> toJson() => {
    'fontSize': fontSize,
    'themeMode': themeMode.name,
    'haptics': haptics,
    'volumeCount': volumeCount,
    'autoAdvance': autoAdvance,
    'easternDigits': easternDigits,
    'seniorMode': seniorMode,
    'morningStart': bounds.morning,
    'eveningStart': bounds.evening,
    'sleepStart': bounds.sleep,
    'reminders': {
      for (final MapEntry(key: kind, value: setting) in reminders.entries)
        kind.category: setting.toJson(),
    },
    'onboarded': onboarded,
    'secondsPerWord': secondsPerWord,
  };

  static const storageKey = 'settings';

  static Future<AppSettings> load(AppDatabase db) async {
    final stored = await db.readValue(storageKey);
    if (stored == null) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(stored) as Map<String, dynamic>);
    } on Object {
      return const AppSettings();
    }
  }
}

/// Read once in main(), before the first frame.
final initialSettingsProvider = Provider<AppSettings>(
  (ref) => const AppSettings(),
);

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(initialSettingsProvider);

  Future<void> change(AppSettings Function(AppSettings) edit) async {
    final before = state;
    final after = state = edit(before);
    final sync = ref.read(syncProvider);
    await ref
        .read(databaseProvider)
        .writeValue(AppSettings.storageKey, jsonEncode(after.toJson()));
    // Only after the write: the sync reads the settings from the database.
    if (!identical(before.reminders, after.reminders) ||
        !identical(before.bounds, after.bounds) ||
        before.easternDigits != after.easternDigits) {
      await sync();
    }
  }

  Future<void> reload() async {
    state = await AppSettings.load(ref.read(databaseProvider));
  }
}
