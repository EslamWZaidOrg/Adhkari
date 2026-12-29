/// When the pictures to share are announced: one of the day, and in its place
/// the weekly ones on Thursday and Friday. Pure, so that it can be tested.
library;

import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/reminder_planner.dart';
import 'package:adhkari/features/share_today/share_pick.dart';

/// Planned this far ahead. They stop if the app is not opened for so long.
const shareWeeks = 4;

/// Ids from 1400 to 1499, apart from all other notifications. Ten for each
/// weekly slot, then forty for the days: more than are planned.
const _shareBase = 1400;
const _idWeeks = 10;
const _dailyBase = _shareBase + 40;
const _idDays = 40;

/// How far a picture keeps after a wird reminder or a prayer alert.
const shareSpacing = Duration(minutes: 10);

/// How long after its time a notification may still be on its way.
const shareLateness = Duration(hours: 1);

bool isShareId(int id) => id >= _shareBase && id < _shareBase + 100;

class PlannedShare {
  const PlannedShare(this.id, this.slot, this.at, this.dhikr);

  final int id;

  /// Null for the picture of the day.
  final ShareSlot? slot;

  /// Local time.
  final DateTime at;
  final Dhikr dhikr;
}

/// When the notification of [slot] is due on the calendar day of [date]. Built
/// from calendar fields, so the wall-clock time survives DST changes. It
/// follows a wird reminder or a prayer alert that would arrive with it.
DateTime shareTimeOn(
  AppSettings settings,
  ContentLibrary content,
  ShareSlot? slot,
  DateTime date,
) {
  final minute = settings.pictures.minuteOf(slot);
  var at = DateTime(date.year, date.month, date.day, minute ~/ 60, minute % 60);
  final others = [
    ...prayerAlertTimes(settings, date),
    for (final kind in WirdKind.timed)
      if (settings.reminders[kind]!.enabled && content.has(kind))
        wirdReminderAt(settings, kind, date),
  ]..sort();
  for (final other in others) {
    if (at.difference(other).abs() < shareSpacing) {
      at = other.add(shareSpacing);
    }
  }
  return at;
}

/// Every notification from yesterday to the end of the planned weeks.
Iterable<PlannedShare> _all(
  DateTime now,
  AppSettings settings,
  ContentLibrary content,
) sync* {
  if (settings.muted || !settings.pictures.any) return;
  final pool = dailySharePool(content);
  for (var i = -1; i < shareWeeks * 7; i++) {
    final date = DateTime(now.year, now.month, now.day + i);
    final announced = settings.pictures.announcedOn(date);
    if (announced == null) continue;
    final slot = announced.slot;
    // The same record as on the home screen of that day.
    final dhikr = slot == null
        ? dailyShare(pool, dayKey(date))
        : weeklyShare(content, slot, date);
    if (dhikr == null) continue;
    final days = daysBetween('2000-01-06', dayKey(date));
    yield PlannedShare(
      slot == null
          ? _dailyBase + days % _idDays
          : _shareBase + slot.index * _idWeeks + days ~/ 7 % _idWeeks,
      slot,
      shareTimeOn(settings, content, slot, date),
      dhikr,
    );
  }
}

List<PlannedShare> planShares({
  required DateTime now,
  required AppSettings settings,
  required ContentLibrary content,
}) => [
  for (final share in _all(now, settings, content))
    if (share.at.isAfter(now)) share,
];

/// The ids that are due but may not have been delivered yet.
Set<int> lateShareIds({
  required DateTime now,
  required AppSettings settings,
  required ContentLibrary content,
}) => {
  for (final share in _all(now, settings, content))
    if (!share.at.isAfter(now) && now.difference(share.at) < shareLateness)
      share.id,
};
