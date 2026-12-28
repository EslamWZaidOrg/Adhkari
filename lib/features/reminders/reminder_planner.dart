import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';

class PlannedReminder {
  const PlannedReminder(this.id, this.kind, this.at);

  final int id;
  final WirdKind kind;

  /// Local time.
  final DateTime at;
}

/// Reminders are planned this far ahead and renewed on every app start.
const reminderDays = 30;

/// Every notification id that belongs to [kind], except the snoozed one.
Iterable<int> reminderIds(WirdKind kind) =>
    Iterable.generate(reminderDays, (i) => (kind.index + 1) * 100 + i);

int snoozeId(WirdKind kind) => 900 + kind.index;

/// One reminder a day for each enabled wird, leaving out a wird that was
/// already completed on the current day.
List<PlannedReminder> planReminders({
  required DateTime now,
  required AppSettings settings,
  required Set<WirdKind> completedToday,
  required ContentLibrary content,
}) {
  final today = settings.bounds.dayKeyAt(now);
  return [
    for (final kind in WirdKind.timed)
      if (settings.reminders[kind]!.enabled && content.has(kind))
        for (final (i, id) in reminderIds(kind).indexed)
          if (_at(now, i, settings.reminders[kind]!.minute) case final at
              when at.isAfter(now) &&
                  !(completedToday.contains(kind) &&
                      settings.bounds.dayKeyAt(at) == today))
            PlannedReminder(id, kind, at),
  ];
}

// Built from calendar fields, so the wall-clock time survives DST changes.
DateTime _at(DateTime now, int days, int minute) =>
    DateTime(now.year, now.month, now.day + days, minute ~/ 60, minute % 60);
