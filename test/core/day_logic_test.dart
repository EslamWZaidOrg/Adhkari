import 'package:adhkari/core/day_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const bounds = DayBounds();

  test('chooses the wird of the time', () {
    WirdKind at(int hour, [int minute = 0]) =>
        bounds.kindAt(DateTime(2026, 3, 10, hour, minute));
    expect(at(3, 59), WirdKind.sleep);
    expect(at(4), WirdKind.morning);
    expect(at(14, 59), WirdKind.morning);
    expect(at(15), WirdKind.evening);
    expect(at(20, 59), WirdKind.evening);
    expect(at(21), WirdKind.sleep);
    expect(at(0), WirdKind.sleep);
  });

  test('reading after midnight belongs to the previous day', () {
    expect(bounds.dayKeyAt(DateTime(2026, 3, 10, 23, 59)), '2026-03-10');
    expect(bounds.dayKeyAt(DateTime(2026, 3, 11, 0, 30)), '2026-03-10');
    expect(bounds.dayKeyAt(DateTime(2026, 3, 11, 3, 59)), '2026-03-10');
    expect(bounds.dayKeyAt(DateTime(2026, 3, 11, 4)), '2026-03-11');
    expect(bounds.dayKeyAt(DateTime(2027, 1, 1, 1)), '2026-12-31');
  });

  test('days are never skipped or repeated across a whole year', () {
    // Covers daylight saving changes when run in a zone that has them, for
    // example with TZ=Africa/Cairo.
    for (var i = 0; i < 366; i++) {
      final noon = DateTime(2026, 1, 1 + i, 12);
      final night = DateTime(2026, 1, 2 + i, 2, 30);
      expect(bounds.dayKeyAt(noon), dayKey(noon));
      if (night.hour < 4) expect(bounds.dayKeyAt(night), dayKey(noon));
      expect(addDays(dayKey(noon), 1), dayKey(DateTime(2026, 1, 2 + i, 12)));
      expect(daysBetween('2026-01-01', dayKey(noon)), i);
    }
  });

  test('the arc moves from 0 to 1 in the day and again at night', () {
    double at(int hour) => bounds.arcProgressAt(DateTime(2026, 3, 10, hour));
    expect(at(4), 0);
    expect(at(20), greaterThan(0.9));
    expect(at(21), 0);
    expect(at(3), greaterThan(0.8));
    for (var h = 0; h < 24; h++) {
      expect(at(h), inInclusiveRange(0, 1));
    }
  });

  test('rejects times out of order', () {
    expect(const DayBounds(morning: 900, evening: 300).isValid, isFalse);
    expect(const DayBounds(evening: 1300, sleep: 1300).isValid, isFalse);
  });
}
