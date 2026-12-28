import 'package:adhkari/core/day_logic.dart';

/// Days until the next review after each success in a row.
const reviewIntervals = [1, 3, 7, 14, 30];

typedef Review = ({int step, String dueDay});

/// An easy review moves to the next interval. A hard one starts over tomorrow.
Review nextReview({
  required int step,
  required bool easy,
  required String today,
}) {
  if (!easy) return (step: 0, dueDay: addDays(today, 1));
  final next = step >= reviewIntervals.length ? step : step + 1;
  return (step: next, dueDay: addDays(today, reviewIntervals[next - 1]));
}

enum HidingLevel { none, quarter, half, allButFirst }

/// Whether the word at [index] of [total] is hidden. Short texts still get at
/// least one hidden word on every level but the first.
bool isWordHidden(HidingLevel level, int index, int total) => switch (level) {
  HidingLevel.none => false,
  HidingLevel.quarter =>
    index % 4 == 3 || (total < 4 && total > 1 && index == total - 1),
  HidingLevel.half => index.isOdd,
  HidingLevel.allButFirst => index > 0,
};
