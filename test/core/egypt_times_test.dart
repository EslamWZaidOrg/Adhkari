import 'dart:io';

import 'package:adhkari/core/prayer_times.dart';
import 'package:flutter_test/flutter_test.dart';

import 'egypt_reference.dart';

void main() {
  final list = CityList.parse(File('assets/cities.tsv').readAsStringSync());

  test('the 27 capitals agree within a minute all year', () {
    final settings = {
      for (final (_, city) in list.capitals)
        city.name: PrayerSettings.forCity(city),
    };
    expect(settings, hasLength(27));
    var rows = 0;
    for (final row in egyptReference.trim().split('\n')) {
      final cells = row.split('|');
      final day = DateTime.parse(cells[1]);
      final prayer = settings[cells[0]]!;
      expect(prayer.method, PrayerMethod.egyptian);
      expect(prayer.hanafi, isFalse);
      final times = prayer.timesOn(day);
      for (final (i, time) in PrayerTime.values.indexed) {
        final t = cells[i + 2];
        final expected = DateTime.utc(
          day.year,
          day.month,
          day.day,
          int.parse(t.substring(0, 2)),
          int.parse(t.substring(2, 4)),
          int.parse(t.substring(4, 6)),
        );
        final off = times[time]!.toUtc().difference(expected).inSeconds.abs();
        expect(off, lessThanOrEqualTo(60), reason: '$row ${time.name}');
      }
      rows++;
    }
    expect(rows, 27 * 28);
  });

  test(
    'the clock of Egypt moves forward in April and back in October',
    () {
      final cairo = PrayerSettings.forCity(list.capitals.first.$2);
      Duration offset(int month, int day) => cairo
          .timesOn(DateTime(2026, month, day))[PrayerTime.dhuhr]!
          .timeZoneOffset;
      // Summer time from the last Friday of April to the last Thursday of
      // October, as since 2023.
      expect(offset(4, 23), const Duration(hours: 2));
      expect(offset(4, 24), const Duration(hours: 3));
      expect(offset(10, 29), const Duration(hours: 3));
      expect(offset(10, 30), const Duration(hours: 2));
      // Noon stays where the sun is.
      final before = cairo.timesOn(DateTime(2026, 4, 23))[PrayerTime.dhuhr]!;
      final after = cairo.timesOn(DateTime(2026, 4, 24))[PrayerTime.dhuhr]!;
      expect(after.hour, before.hour + 1);
    },
    skip: Platform.environment['TZ'] == 'Africa/Cairo'
        ? false
        : 'needs TZ=Africa/Cairo',
  );
}
