import 'package:adhkari/app/labels.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/sync.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale, ThemeMode;

import '../support/app.dart';

void main() {
  test('the sync after a change already sees the new settings', () async {
    final app = TestApp();
    final seen = <AppSettings>[];
    final container = ProviderContainer(
      overrides: [
        ...app.overrides,
        syncProvider.overrideWithValue(
          () async => seen.add(await AppSettings.load(app.db)),
        ),
      ],
    );
    final settings = container.read(settingsProvider.notifier);

    await settings.change(
      (s) => s.copyWith(
        reminders: {
          ...s.reminders,
          WirdKind.evening: const ReminderSetting(enabled: true, minute: 1000),
        },
      ),
    );
    expect(seen.single.reminders[WirdKind.evening]!.enabled, isTrue);

    await settings.change(
      (s) => s.copyWith(bounds: const DayBounds(morning: 300)),
    );
    expect(seen.last.bounds.morning, 300);

    await settings.change((s) => s.copyWith(fontSize: 30));
    expect(seen, hasLength(2));

    // The same number of days, now chosen: a correction no longer applies.
    await settings.change((s) => s.copyWith(hijriAdjustment: 0));
    expect(seen, hasLength(3));
    container.dispose();
    await app.db.close();
  });

  test('light is the theme of new installs and stored choices stay', () {
    expect(const AppSettings().themeMode, ThemeMode.light);
    for (final mode in ThemeMode.values) {
      final json = AppSettings(themeMode: mode).toJson();
      expect(AppSettings.fromJson(json).themeMode, mode);
    }
    final old = const AppSettings().toJson()..remove('theme');
    expect(AppSettings.fromJson(old).themeMode, ThemeMode.system);
    expect(AppSettings.fromJson({'theme': 'sepia'}).themeMode, ThemeMode.light);
    // Dark was the default under the old key, so it was not always a choice.
    for (final (stored, read) in [
      ('dark', ThemeMode.light),
      ('light', ThemeMode.light),
      ('system', ThemeMode.system),
    ]) {
      expect(AppSettings.fromJson({'themeMode': stored}).themeMode, read);
    }
  });

  test('the Hijri adjustment is saved and damaged values are dropped', () {
    expect(const AppSettings().hijriAdjustment, 0);
    for (var days = -2; days <= 2; days++) {
      final settings = const AppSettings().copyWith(hijriAdjustment: days);
      expect(AppSettings.fromJson(settings.toJson()).hijriAdjustment, days);
    }
    for (final bad in [3, -3, 1.5, '1', null]) {
      expect(
        AppSettings.fromJson({'hijriAdjustment': bad}).hijriAdjustment,
        0,
        reason: '$bad',
      );
    }
  });

  test('the Hijri date is written in both languages', () {
    final date = DateTime(2027, 2, 8);
    final arabic = lookupAppLocalizations(const Locale('ar'));
    final english = lookupAppLocalizations(const Locale('en'));
    expect(arabic.hijriDate(date, const AppSettings()), '١ رمضان ١٤٤٨ هـ');
    expect(
      english.hijriDate(
        date,
        const AppSettings(language: AppLanguage.english, hijriAdjustment: 1),
      ),
      '2 Ramadan 1448 AH',
    );
  });

  test('shares are counted for each day and in all', () {
    var stats = const ShareStats();
    stats = stats.sharedOn('2026-03-19').sharedOn('2026-03-19');
    expect((stats.total, stats.on('2026-03-19')), (2, 2));
    expect(stats.on('2026-03-20'), 0);
    stats = stats.sharedOn('2026-03-20');
    expect((stats.total, stats.on('2026-03-20')), (3, 1));
    final again = ShareStats.fromJson(stats.toJson());
    expect((again.total, again.lastDay), (3, '2026-03-20'));
    expect(ShareStats.fromJson({'total': -4, 'lastDay': 5}).total, 0);
  });

  test('a look chosen before ivory came first is forgotten once', () {
    final json = const SharePrefs(look: 'midnight').toJson();
    expect(SharePrefs.fromJson(json).look, 'midnight');
    expect(SharePrefs.fromJson(json..remove('looks')).look, isNull);
  });
}
