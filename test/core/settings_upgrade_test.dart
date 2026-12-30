import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, dynamic> stored(int morning, {bool upgraded = false}) => {
    'reminders': {
      WirdKind.morning.category: {'enabled': true, 'minute': morning},
    },
    'afterPrayer': {'enabled': true, 'value': 20},
    if (upgraded) 'pinned': false,
  };

  test('an untouched old time follows the prayer from now on', () {
    final s = AppSettings.fromJson(stored(6 * 60));
    final morning = s.reminders[WirdKind.morning]!;
    expect(morning.enabled, isTrue);
    expect(morning.prayer, PrayerTime.fajr);
    expect(s.afterPrayer.value, 10);
    expect(s.afterPrayer.enabled, isTrue);
  });

  test('a chosen time and a newer choice stay', () {
    expect(
      AppSettings.fromJson(stored(7 * 60)).reminders[WirdKind.morning]!.prayer,
      isNull,
    );
    final s = AppSettings.fromJson(stored(6 * 60, upgraded: true));
    expect(s.reminders[WirdKind.morning]!.prayer, isNull);
    expect(s.afterPrayer.value, 20);
  });
}
