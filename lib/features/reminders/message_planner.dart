/// The note of the app, one a day: which day says what, and when. Pure, so
/// that it can be tested.
library;

import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/nudge_planner.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/reminder_planner.dart';
import 'package:adhkari/features/reminders/share_planner.dart';
import 'package:adhkari/features/share_today/share_pick.dart';
import 'package:adhkari/features/suggestions/rotation.dart';
import 'package:adhkari/features/suggestions/suggestion_pool.dart';

/// Planned this far ahead. They stop if the app is not opened for so long.
const messageDays = 7;

/// How far the note keeps from every other notification of the app.
const messageSpacing = Duration(hours: 1);

/// Ids from 1500 to 1599, apart from all other notifications.
const _messageBase = 1500;
const _idDays = 14;

/// The note is not moved earlier or later than this, unless the user chose a
/// time outside it.
const _earliest = 8 * 60;
const _latest = 22 * 60;
const _reach = 4 * 60;

/// Every such day the note is about a wird that is still waiting.
const _wirdEvery = 3;

bool isMessageId(int id) => id >= _messageBase && id < _messageBase + 100;

class PlannedMessage {
  const PlannedMessage(this.id, this.at, {this.dhikr, this.wird});

  final int id;

  /// Local time.
  final DateTime at;

  /// The text of the note, or null when it is about [wird].
  final Dhikr? dhikr;

  /// The wird that is still waiting.
  final WirdKind? wird;
}

/// The note of every day from today on, the past ones too.
Iterable<PlannedMessage> _all(
  DateTime now,
  AppSettings settings,
  ContentLibrary content,
  Set<WirdKind> completedToday,
  int seed,
) sync* {
  final message = settings.message;
  if (settings.muted || !message.enabled) return;
  // Hadiths are read on their own, so the note is a dhikr or a supplication.
  final order = rotationOrder([
    for (final d in suggestionPool(content))
      if (suggestionTypeOf(d) != SuggestionType.hadith) d,
  ], seed ^ 0x6d7367);
  final today = DateTime(now.year, now.month, now.day);
  // With the ones of today that have passed, so that a new plan of the same
  // day keeps the same times.
  final nudges = planNudges(
    now: today,
    settings: settings,
    content: content,
    seed: seed,
  );
  final pictures = dailySharePool(content);
  for (var i = 0; i < messageDays; i++) {
    final date = DateTime(now.year, now.month, now.day + i);
    final key = dayKey(date);
    final number = daysBetween('2000-01-01', key);
    final at = _timeOn(settings, content, nudges, date);
    if (at == null) continue;
    final id = _messageBase + number % _idDays;
    final wird = number % _wirdEvery == 0
        ? _waiting(settings, content, at, now, completedToday)
        : null;
    if (wird != null) {
      yield PlannedMessage(id, at, wird: wird);
      continue;
    }
    if (order.isEmpty) continue;
    // Not what another notification of the day says.
    final taken = {
      dailyShare(pictures, key)?.id,
      if (ShareSlot.on(date) case final slot?)
        weeklyShare(content, slot, date)?.id,
      for (final n in nudges)
        if (dayKey(n.at) == key) n.dhikr?.id,
    };
    var index = number % order.length;
    for (var step = 0; step < order.length; step++) {
      if (!taken.contains(order[index].id)) break;
      index = (index + 1) % order.length;
    }
    yield PlannedMessage(id, at, dhikr: order[index]);
  }
}

/// The wird of the time of [at] that is not finished, if there is one.
WirdKind? _waiting(
  AppSettings settings,
  ContentLibrary content,
  DateTime at,
  DateTime now,
  Set<WirdKind> completedToday,
) {
  final bounds = settings.boundsAt(at);
  final minute = at.hour * 60 + at.minute;
  final kind = minute >= bounds.evening
      ? WirdKind.evening
      : minute >= bounds.morning
      ? WirdKind.morning
      : null;
  if (kind == null || !content.has(kind)) return null;
  // What will be done on a later day is not known yet: finishing a wird plans
  // everything again.
  if (completedToday.contains(kind) &&
      settings.dayKeyAt(at) == settings.dayKeyAt(now)) {
    return null;
  }
  return kind;
}

/// The chosen time of [date], or the nearest one that is [messageSpacing] away
/// from every other notification. Null when there is no such time.
DateTime? _timeOn(
  AppSettings settings,
  ContentLibrary content,
  List<PlannedNudge> nudges,
  DateTime date,
) {
  final others = [
    ...prayerAlertTimes(settings, date),
    for (final kind in WirdKind.timed)
      if (settings.reminders[kind]!.enabled && content.has(kind))
        for (final back in [-1, 0, 1])
          wirdReminderAt(
            settings,
            kind,
            DateTime(date.year, date.month, date.day + back),
          ),
    for (final n in nudges) n.at,
    if (settings.pictures.announcedOn(date) case final picture?)
      shareTimeOn(settings, content, picture.slot, date),
  ];
  final wanted = settings.message.minute;
  final from = wanted < _earliest ? wanted : _earliest;
  final to = wanted > _latest ? wanted : _latest;
  DateTime? free(int minute) {
    if (minute < from || minute > to) return null;
    // Built from calendar fields, so the wall-clock time survives DST changes.
    final at = DateTime(
      date.year,
      date.month,
      date.day,
      minute ~/ 60,
      minute % 60,
    );
    final clear = others.every(
      (other) => at.difference(other).abs() >= messageSpacing,
    );
    return clear ? at : null;
  }

  for (var step = 0; step <= _reach; step += 5) {
    final at = free(wanted + step) ?? free(wanted - step);
    if (at != null) return at;
  }
  return null;
}

List<PlannedMessage> planMessages({
  required DateTime now,
  required AppSettings settings,
  required ContentLibrary content,
  required Set<WirdKind> completedToday,
  required int seed,
}) => [
  for (final message in _all(now, settings, content, completedToday, seed))
    if (message.at.isAfter(now)) message,
];

/// The ids that are due but may not have been delivered yet.
Set<int> lateMessageIds({
  required DateTime now,
  required AppSettings settings,
  required ContentLibrary content,
  required int seed,
}) => {
  for (final message in _all(now, settings, content, const {}, seed))
    if (!message.at.isAfter(now) && now.difference(message.at) < shareLateness)
      message.id,
};
