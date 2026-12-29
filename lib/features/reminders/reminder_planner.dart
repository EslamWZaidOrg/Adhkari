import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/nudge_planner.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';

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
  final today = settings.dayKeyAt(now);
  return [
    for (final kind in WirdKind.timed)
      if (!settings.muted &&
          settings.reminders[kind]!.enabled &&
          content.has(kind))
        for (final (i, id) in reminderIds(kind).indexed)
          if (wirdReminderAt(
                settings,
                kind,
                DateTime(now.year, now.month, now.day + i),
              )
              case final at
              when at.isAfter(now) &&
                  !(completedToday.contains(kind) &&
                      settings.dayKeyAt(at) == today))
            PlannedReminder(id, kind, at),
  ];
}

/// When the reminder of [kind] really arrives on [date]. One that would come
/// together with a prayer notification follows it by [prayerSpacing].
DateTime wirdReminderAt(AppSettings settings, WirdKind kind, DateTime date) {
  final at = settings.reminderOn(kind, date);
  final prayers = [...prayerAlertTimes(settings, at)]..sort();
  var moved = at;
  for (final prayer in prayers) {
    if (moved.difference(prayer).abs() < prayerSpacing) {
      moved = prayer.add(prayerSpacing);
    }
  }
  return moved;
}
