/// Which dhikr notifications to schedule. Pure, so that it can be tested.
library;

import 'dart:math';

import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/reminder_planner.dart';
import 'package:adhkari/features/reminders/share_planner.dart';
import 'package:adhkari/features/suggestions/rotation.dart';
import 'package:adhkari/features/suggestions/suggestion_pool.dart';

/// Planned this far ahead. They stop if the app is not opened for so long.
const nudgeDays = 7;

/// How far a dhikr notification keeps from a wird reminder.
const nudgeSpacing = Duration(minutes: 45);

/// How far a dhikr notification keeps from a prayer notification.
const prayerSpacing = Duration(minutes: 10);

/// Ids from 1000 to 1299, apart from the wird reminders, their snoozed ones
/// and the test notification.
const _nudgeBase = 1000;
const _fridayBase = 1200;
const _idDays = 14;
const _idsPerDay = 8;

bool isNudgeId(int id) => id >= _nudgeBase && id < 1300;

class PlannedNudge {
  const PlannedNudge(this.id, this.at, [this.dhikr]);

  final int id;

  /// Local time.
  final DateTime at;

  /// Null for the Friday reminder, which has no religious text.
  final Dhikr? dhikr;
}

List<PlannedNudge> planNudges({
  required DateTime now,
  required AppSettings settings,
  required ContentLibrary content,
  required int seed,
  bool past = false,
}) {
  final nudges = settings.nudges;
  if (settings.muted || !(nudges.enabled || nudges.friday)) return const [];
  final order = !nudges.enabled
      ? const <Dhikr>[]
      : rotationOrder([
          for (final d in suggestionPool(content))
            if (nudges.types.contains(suggestionTypeOf(d))) d,
        ], seed);
  final plan = <PlannedNudge>[];
  for (var i = past ? -1 : 0; i < nudgeDays; i++) {
    final date = DateTime(now.year, now.month, now.day + i);
    final key = dayKey(date);
    final number = daysBetween('2000-01-01', key);
    final idDay = number % _idDays;
    if (order.isNotEmpty) {
      for (final (slot, at) in _times(date, settings, content).indexed) {
        if (at == null || !(past || at.isAfter(now))) continue;
        plan.add(
          PlannedNudge(
            _nudgeBase + idDay * _idsPerDay + slot,
            at,
            // Each slot of each day has the next text of the order, so that
            // texts do not repeat and a new plan changes nothing.
            order[(number * nudges.perDay + slot) % order.length],
          ),
        );
      }
    }
    if (nudges.friday && date.weekday == DateTime.friday) {
      final at = _atMinute(date, nudges.fridayMinute);
      if (past || at.isAfter(now)) {
        plan.add(PlannedNudge(_fridayBase + idDay, at));
      }
    }
  }
  return plan;
}

/// Built from calendar fields, so the wall-clock time survives DST changes.
DateTime _atMinute(DateTime date, int minute) =>
    DateTime(date.year, date.month, date.day, minute ~/ 60, minute % 60);

/// One time for each slot of [date], spread over the window with a little
/// variation from day to day. Null where no time is far enough from the wird
/// reminders and the prayer notifications.
List<DateTime?> _times(
  DateTime date,
  AppSettings settings,
  ContentLibrary content,
) {
  final nudges = settings.nudges;
  final width = (nudges.to - nudges.from) / nudges.perDay;
  final jitter = min(width ~/ 4, 20);
  // Also the day before: a late prayer time can carry past midnight.
  final wirds = [
    for (final kind in WirdKind.timed)
      if (settings.reminders[kind]!.enabled && content.has(kind))
        for (final back in [0, 1])
          wirdReminderAt(
            settings,
            kind,
            DateTime(date.year, date.month, date.day - back),
          ),
  ];
  final prayers = prayerAlertTimes(settings, date);
  final pictures = [
    if (settings.pictures.announcedOn(date) case final picture?)
      shareTimeOn(settings, content, picture.slot, date),
  ];
  final apart = min(width ~/ 2, 30);
  final taken = <int>[];
  bool free(int minute) =>
      minute >= nudges.from &&
      minute <= nudges.to &&
      taken.every((other) => (other - minute).abs() >= apart) &&
      [...wirds, ...pictures].every(
        (w) => _atMinute(date, minute).difference(w).abs() >= nudgeSpacing,
      ) &&
      prayers.every(
        (p) => _atMinute(date, minute).difference(p).abs() >= prayerSpacing,
      );

  int? near(int wanted) {
    for (var step = 0; step <= nudges.to - nudges.from; step += 5) {
      if (free(wanted + step)) return wanted + step;
      if (free(wanted - step)) return wanted - step;
    }
    return null;
  }

  return [
    for (var slot = 0; slot < nudges.perDay; slot++)
      () {
        final shift =
            stableHash('${dayKey(date)}:$slot') % (jitter * 2 + 1) - jitter;
        final wanted = (nudges.from + width * (slot + 0.5)).round() + shift;
        final minute = near(wanted.clamp(nudges.from, nudges.to));
        if (minute == null) return null;
        taken.add(minute);
        return _atMinute(date, minute);
      }(),
  ];
}
