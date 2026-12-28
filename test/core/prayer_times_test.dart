import 'dart:io';

import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/prayer/time_zones.dart';
import 'package:flutter_test/flutter_test.dart';

/// Computed with the Python package "astral" 3, which has its own solar code:
/// city | day | dawn | sunrise | noon | asr | sunset | nightfall, in UTC.
const _reference = '''
Cairo|2026-01-15|2026-01-15T03:20:26Z|2026-01-15T04:51:58Z|2026-01-15T10:04:14Z|2026-01-15T12:57:43Z|2026-01-15T15:17:01Z|2026-01-15T16:39:01Z
Cairo|2026-06-21|2026-06-21T01:08:00Z|2026-06-21T02:54:31Z|2026-06-21T09:56:43Z|2026-06-21T13:32:21Z|2026-06-21T16:59:05Z|2026-06-21T18:33:02Z
Cairo|2026-10-01|2026-10-01T02:21:42Z|2026-10-01T03:48:29Z|2026-10-01T09:44:50Z|2026-10-01T13:08:01Z|2026-10-01T15:40:29Z|2026-10-01T16:57:51Z
Makkah|2026-01-15|2026-01-15T02:40:31Z|2026-01-15T04:01:12Z|2026-01-15T09:29:55Z|2026-01-15T12:37:34Z|2026-01-15T14:59:04Z|2026-01-15T16:29:04Z
Makkah|2026-06-21|2026-06-21T01:11:08Z|2026-06-21T02:39:29Z|2026-06-21T09:22:24Z|2026-06-21T12:42:20Z|2026-06-21T16:05:29Z|2026-06-21T17:35:29Z
Makkah|2026-10-01|2026-10-01T01:55:48Z|2026-10-01T03:12:03Z|2026-10-01T09:10:31Z|2026-10-01T12:33:53Z|2026-10-01T15:08:26Z|2026-10-01T16:38:26Z
Jakarta|2026-01-15|2026-01-14T21:34:11Z|2026-01-14T22:49:19Z|2026-01-15T05:01:54Z|2026-01-15T08:26:56Z|2026-01-15T11:15:02Z|2026-01-15T12:25:47Z
Jakarta|2026-06-21|2026-06-20T21:46:38Z|2026-06-20T23:01:53Z|2026-06-21T04:54:23Z|2026-06-21T08:16:23Z|2026-06-21T10:47:12Z|2026-06-21T11:58:06Z
Jakarta|2026-10-01|2026-09-30T21:28:00Z|2026-09-30T22:37:31Z|2026-10-01T04:42:30Z|2026-10-01T07:48:33Z|2026-10-01T10:46:58Z|2026-10-01T11:52:27Z
Auckland|2026-01-15|2026-01-14T15:31:55Z|2026-01-14T17:19:02Z|2026-01-15T00:30:10Z|2026-01-15T04:20:54Z|2026-01-15T07:41:57Z|2026-01-15T09:22:00Z
Auckland|2026-06-21|2026-06-20T18:00:41Z|2026-06-20T19:34:08Z|2026-06-21T00:22:39Z|2026-06-21T02:53:49Z|2026-06-21T05:11:24Z|2026-06-21T06:39:38Z
Auckland|2026-10-01|2026-09-30T16:28:19Z|2026-09-30T17:56:22Z|2026-10-01T00:10:46Z|2026-10-01T03:42:37Z|2026-10-01T06:24:17Z|2026-10-01T07:47:10Z
New York|2026-01-15|2026-01-15T10:41:06Z|2026-01-15T12:18:09Z|2026-01-15T17:05:09Z|2026-01-15T19:33:52Z|2026-01-15T21:52:57Z|2026-01-15T23:24:37Z
New York|2026-06-21|2026-06-21T07:17:55Z|2026-06-21T09:25:03Z|2026-06-21T16:57:38Z|2026-06-21T20:58:09Z|2026-06-22T00:30:18Z|2026-06-22T02:28:10Z
New York|2026-10-01|2026-10-01T09:21:15Z|2026-10-01T10:52:46Z|2026-10-01T16:45:45Z|2026-10-01T20:03:12Z|2026-10-01T22:37:38Z|2026-10-02T00:05:17Z
Honolulu|2026-01-15|2026-01-15T15:53:24Z|2026-01-15T17:11:44Z|2026-01-15T22:40:39Z|2026-01-16T01:48:48Z|2026-01-16T04:09:43Z|2026-01-16T05:23:39Z
Honolulu|2026-06-21|2026-06-21T14:25:00Z|2026-06-21T15:50:36Z|2026-06-21T22:33:08Z|2026-06-22T01:53:20Z|2026-06-22T05:15:53Z|2026-06-22T06:36:15Z
Honolulu|2026-10-01|2026-10-01T15:08:53Z|2026-10-01T16:22:55Z|2026-10-01T22:21:15Z|2026-10-02T01:44:19Z|2026-10-02T04:19:38Z|2026-10-02T05:29:18Z
''';

final cityList = CityList.parse(File('assets/cities.tsv').readAsStringSync());

City city(String name, String country) =>
    cityList.cities.firstWhere((c) => c.name == name && c.country == country);

void main() {
  test('times agree with an independent calculation', () {
    final settings = {
      'Cairo': PrayerSettings.forCity(city('Cairo', 'EGY')),
      'Makkah': PrayerSettings.forCity(city('Makkah', 'SAU')),
      for (final (name, country) in const [
        ('Jakarta', 'IDN'),
        ('Auckland', 'NZL'),
        ('New York', 'USA'),
        ('Honolulu', 'USA'),
      ])
        name: PrayerSettings(
          city: city(name, country),
          method: PrayerMethod.muslimWorldLeague,
        ),
    };
    expect(settings['Cairo']!.method, PrayerMethod.egyptian);
    expect(settings['Makkah']!.method, PrayerMethod.ummAlQura);
    for (final row in _reference.trim().split('\n')) {
      final cells = row.split('|');
      final day = parseDayKey(cells[1]);
      final times = settings[cells[0]]!.timesOn(day);
      for (final (i, prayer) in PrayerTime.values.indexed) {
        final expected = DateTime.parse(cells[i + 2]);
        final off = times[prayer]!.toUtc().difference(expected).inSeconds;
        // The methods round and add a minute to noon, and the reference takes
        // some events near midnight UTC from the day before.
        expect(off.abs(), lessThan(180), reason: '$row $prayer');
      }
    }
  });

  test('every city and method gives ordered times all year', () {
    final days = [
      for (var month = 1; month <= 12; month++) DateTime(2026, month, 21),
    ];
    void check(PrayerSettings settings) {
      for (final day in days) {
        final times = settings.timesOn(day).values.toList();
        for (var i = 1; i < times.length; i++) {
          expect(
            times[i].isAfter(times[i - 1]),
            isTrue,
            reason: '${settings.city.name} ${settings.method} $day $times',
          );
        }
      }
    }

    for (final c in cityList.cities.where((c) => c.latitude.abs() < 60)) {
      check(PrayerSettings.forCity(c));
    }
    for (final method in PrayerMethod.values) {
      check(PrayerSettings(city: city('Cairo', 'EGY'), method: method));
    }
  });

  test('the polar day and night do not break anything', () {
    for (final c in cityList.cities.where((c) => c.latitude.abs() >= 60)) {
      final settings = AppSettings(prayer: PrayerSettings.forCity(c));
      for (var month = 1; month <= 12; month++) {
        final day = DateTime(2026, month, 21, 12);
        expect(settings.prayer!.timesOn(day), hasLength(6));
        expect(settings.boundsAt(day).isValid, isTrue);
        expect(settings.prayer!.nextAfter(day).$2.isAfter(day), isTrue);
      }
    }
  });

  test('adjustments and Hanafi Asr move the times', () {
    final base = PrayerSettings.forCity(city('Cairo', 'EGY'));
    final day = DateTime(2026, 3, 10);
    final moved = base.copyWith(
      hanafi: true,
      adjustments: {PrayerTime.fajr: -3},
    );
    Duration shift(PrayerTime p) =>
        moved.timesOn(day)[p]!.difference(base.timesOn(day)[p]!);
    expect(shift(PrayerTime.fajr), const Duration(minutes: -3));
    expect(shift(PrayerTime.asr).inMinutes, greaterThan(30));
    expect(shift(PrayerTime.maghrib), Duration.zero);
  });

  test('settings survive storage, and damaged ones are dropped', () {
    final prayer = PrayerSettings.forCity(city('Cairo', 'EGY'))
        .copyWith(hanafi: true, adjustments: {PrayerTime.isha: 5});
    final settings = AppSettings(
      language: AppLanguage.english,
      prayer: prayer,
      reminders: {
        ...AppSettings.defaultReminders,
        WirdKind.evening: const ReminderSetting(
          enabled: true,
          minute: 1000,
          prayer: PrayerTime.asr,
          offset: 20,
        ),
      },
    );
    final json = settings.toJson();
    final copy = AppSettings.fromJson(json);
    expect(copy.toJson().toString(), json.toString());
    expect(copy.reminders[WirdKind.evening]!.prayer, PrayerTime.asr);
    expect(settings.withoutCity().prayer, isNull);
    expect(settings.withoutCity().language, AppLanguage.english);

    expect(PrayerSettings.fromJson({'city': 1}), isNull);
    expect(
      PrayerSettings.fromJson({
        'city': {...prayer.city.toJson(), 'latitude': 900},
      }),
      isNull,
    );
    // The morning reminder cannot follow Asr.
    final wrong = AppSettings.fromJson({
      'reminders': {
        'morning': {'enabled': true, 'minute': 5, 'prayer': 'asr'},
      },
    });
    expect(wrong.reminders[WirdKind.morning]!.prayer, isNull);
  });

  test('cities on the clock of the phone come first', () {
    final now = DateTime(2026, 3, 10, 12);
    final sorted = nearbyFirst(cityList.cities, now);
    expect(sorted, hasLength(cityList.cities.length));
    expect(isOtherTimeZone(sorted.first, now), isFalse);
    if (Platform.environment['TZ'] == 'Africa/Cairo') {
      expect(sorted.first.name, 'Cairo');
    }
  });

  test('cities are found in both languages, ignoring marks and "al"', () {
    String first(String query) => cityList.search(query).first.name;
    expect(first('القاهره'), 'Cairo');
    expect(first('منصورة'), 'El Mansura');
    expect(first('cairo'), 'Cairo');
    expect(first('izmir'), 'İzmir');
    expect(
      cityList.search('مصر').map((c) => c.name),
      containsAll(['Cairo', 'Aswan']),
    );
    expect(cityList.search('xyzxyz'), isEmpty);
    for (final c in cityList.cities) {
      expect(c.name, isNotEmpty);
      expect(c.nameAr, isNotEmpty);
    }
  });
}
