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

/// The second reminder of an unread wird.
class PlannedAgain {
  const PlannedAgain(this.id, this.kind, this.at);

  final int id;
  final WirdKind kind;

  /// Local time.
  final DateTime at;
}

/// Ids from 2000 to 2059: one for each wird of each of twenty days.
const _againBase = 2000;
const _againDays = 20;

/// The second reminder that follows [first], if the user asked for one. Its id
/// comes from that of [first]: 20 divides 40, so the days stay apart.
PlannedAgain? againAfter(PlannedReminder first, AppSettings settings) {
  final minutes = settings.reminders[first.kind]!.again;
  if (minutes == 0) return null;
  final day = first.id % 100 % _againDays;
  return PlannedAgain(
    _againBase + day * WirdKind.timed.length + first.kind.index,
    first.kind,
    first.at.add(Duration(minutes: minutes)),
  );
}

/// Every id of a second reminder of [kind].
Iterable<int> againIds(WirdKind kind) => Iterable.generate(
  _againDays,
  (day) => _againBase + day * WirdKind.timed.length + kind.index,
);

/// Reminders are planned this far ahead and renewed on every app start.
const reminderDays = 14;

/// More days than are planned, so that two planned days never share an id.
const _idDays = 40;

/// Every notification id that belongs to [kind], except the snoozed one.
Iterable<int> reminderIds(WirdKind kind) =>
    Iterable.generate(100, (i) => (kind.index + 1) * 100 + i);

/// The id of the reminder of [kind] on the calendar day of [date]. It stays
/// the same however often the day is planned again.
int reminderId(WirdKind kind, DateTime date) =>
    (kind.index + 1) * 100 + daysBetween('2000-01-01', dayKey(date)) % _idDays;

int snoozeId(WirdKind kind) => 900 + kind.index;

/// One reminder a day for each enabled wird, leaving out a wird that was
/// already completed on the current day. With [past] also the ones of
/// yesterday and today that are due already.
List<PlannedReminder> planReminders({
  required DateTime now,
  required AppSettings settings,
  required Set<WirdKind> completedToday,
  required ContentLibrary content,
  bool past = false,
}) {
  final today = settings.dayKeyAt(now);
  return [
    for (final kind in WirdKind.timed)
      if (!settings.muted &&
          settings.reminders[kind]!.enabled &&
          content.has(kind))
        for (var i = past ? -1 : 0; i < reminderDays; i++)
          if (DateTime(now.year, now.month, now.day + i) case final date)
            if (wirdReminderAt(settings, kind, date) case final at
                when (past || at.isAfter(now)) &&
                    !(completedToday.contains(kind) &&
                        settings.dayKeyAt(at) == today))
              PlannedReminder(reminderId(kind, date), kind, at),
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
