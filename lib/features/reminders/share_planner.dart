/// When the two weekly pictures are announced. Pure, so that it can be tested.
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
/// slot, more than the weeks that are planned.
const _shareBase = 1400;
const _idWeeks = 10;

/// How far a weekly picture keeps after a wird reminder or a prayer alert.
const shareSpacing = Duration(minutes: 10);

/// How long after its time a notification may still be on its way.
const shareLateness = Duration(hours: 1);

bool isShareId(int id) => id >= _shareBase && id < _shareBase + 100;

class PlannedShare {
  const PlannedShare(this.id, this.slot, this.at, this.dhikr);

  final int id;
  final ShareSlot slot;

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
  ShareSlot slot,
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

/// Every weekly notification from yesterday to the end of the planned weeks.
Iterable<PlannedShare> _all(
  DateTime now,
  AppSettings settings,
  ContentLibrary content,
) sync* {
  if (settings.muted || !settings.pictures.any) return;
  for (var i = -1; i < shareWeeks * 7; i++) {
    final date = DateTime(now.year, now.month, now.day + i);
    final slot = ShareSlot.on(date);
    if (slot == null || !settings.pictures.isOn(slot)) continue;
    final dhikr = weeklyShare(content, slot, date);
    if (dhikr == null) continue;
    final week = daysBetween('2000-01-06', dayKey(date)) ~/ 7;
    yield PlannedShare(
      _shareBase + slot.index * _idWeeks + week % _idWeeks,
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
