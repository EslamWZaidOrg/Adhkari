import 'package:adhkari/core/hijri.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Checked against the Umm al-Qura tables of the Python package hijridate
  // 2.7.0, which is independent of the Dart package used by the app.
  final known = {
    DateTime(2024, 3, 11): const HijriDate(1445, 9, 1),
    DateTime(2024, 7, 7): const HijriDate(1446, 1, 1),
    DateTime(2025, 3, 1): const HijriDate(1446, 9, 1),
    DateTime(2025, 6, 26): const HijriDate(1447, 1, 1),
    DateTime(2026, 2, 18): const HijriDate(1447, 9, 1),
    DateTime(2026, 12, 28): const HijriDate(1448, 7, 19),
    DateTime(2027, 2, 8): const HijriDate(1448, 9, 1),
    DateTime(2028, 5, 5): const HijriDate(1449, 12, 10),
    DateTime(2029, 9, 9): const HijriDate(1451, 4, 30),
    DateTime(2030, 12, 31): const HijriDate(1452, 9, 6),
  };

  test('dates match the reference', () {
    for (final MapEntry(key: date, value: hijri) in known.entries) {
      expect(hijriDateOf(date), hijri, reason: '$date');
    }
  });

  test('the time of day does not change the date', () {
    expect(
      hijriDateOf(DateTime(2027, 2, 8, 23, 59)),
      const HijriDate(1448, 9, 1),
    );
  });

  test('the adjustment moves the date by whole days', () {
    final day = DateTime(2027, 2, 8);
    expect(hijriDateOf(day, adjustment: 1), const HijriDate(1448, 9, 2));
    expect(hijriDateOf(day, adjustment: -1), hijriDateOf(DateTime(2027, 2, 7)));
    expect(hijriDateOf(day, adjustment: -1).month, 8);
  });

  test('a clock far outside the tables does not throw', () {
    expect(() => hijriDateOf(DateTime(1900)), returnsNormally);
    expect(() => hijriDateOf(DateTime(2200)), returnsNormally);
  });
}
