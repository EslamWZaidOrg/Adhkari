/// Every notification the app plans, of every kind, in one list: nothing at
/// the same time as something else, and nothing in the night but the prayers
/// and the wirds at the times of the user. Pure but for [loadReminderFacts].
library;

import 'dart:math';

import 'package:adhkari/features/remote/remote_store.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/core/my_wird.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/features/khatma/khatma_due.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/message_planner.dart';
import 'package:adhkari/features/reminders/nudge_planner.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/reminder_planner.dart';
import 'package:adhkari/features/reminders/season_planner.dart';
import 'package:adhkari/features/reminders/share_planner.dart';
import 'package:adhkari/features/reminders/voice/voice_plan.dart';
import 'package:adhkari/features/suggestions/rotation.dart';
import 'package:adhkari/features/suggestions/suggestion_controller.dart';

/// Planned this far ahead. They stop if the app is not opened for so long.
const extraDays = 14;

/// How long after its time a notification may still be on its way: Android may
/// deliver an inexact alarm late, and it must not be cancelled meanwhile.
const notificationLateness = Duration(hours: 1);

/// The least time between two notifications, except two of the prayers.
const notificationGap = Duration(minutes: 10);

/// Nothing but the prayers and the wirds from 23:00 to 6:00, in minutes after
/// midnight.
const quietFrom = 23 * 60;
const quietTo = 6 * 60;

/// How far a notification is moved, at most, to keep apart from the others.
const _reach = 120;

/// Ids from 1700 (after the prayers), 1800 (my wird), 1840 (the khatma), 1880
/// (the reading of the Quran) and 1900 (reviews).
const _afterBase = 1700;
const _myWirdBase = 1800;
const _khatmaBase = 1840;
const _quranBase = 1880;
const _quranIdDays = 20;
const _memoBase = 1900;
const _afterIdDays = 20;
const _idDays = 40;

/// The ids of planned notifications: the wird reminders from 100 to 399 and
/// everything from 1000 to 2199. Snoozed ones and the tests are elsewhere.
bool isPlannedId(int id) =>
    (id >= 100 && id < 400) || (id >= 1000 && id < 2200);

/// What the plan needs to know besides the settings.
class ReminderFacts {
  const ReminderFacts({
    this.completed = const {},
    this.myWirdSize = 0,
    this.myWirdFinished = false,
    this.firstReviewDay,
    this.seed = 0,
    this.khatmaFrom,
    this.khatmaDone = false,
    this.quranReadToday = false,
    this.hijri = const [],
    this.recordedAdhan = true,
  });

  /// The wirds finished today.
  final Set<WirdKind> completed;
  final int myWirdSize;

  /// The wird of the user is finished for today.
  final bool myWirdFinished;

  /// The first day on which something is to be reviewed, if anything is.
  final String? firstReviewDay;

  /// The order of the suggested texts.
  final int seed;

  /// The first day on which a running khatma has something to read, if one
  /// runs.
  final String? khatmaFrom;

  /// Today's part of every running khatma was read.
  final bool khatmaDone;

  /// Something of the Quran was read today.
  final bool quranReadToday;

  /// What the server says: the Hijri correction by country, and whether the
  /// recorded adhan is on.
  final List<RemoteCorrection> hijri;
  final bool recordedAdhan;
}

Future<ReminderFacts> loadReminderFacts({
  required AppDatabase db,
  required AppSettings settings,
  required ContentLibrary content,
  required DateTime now,
  Future<QuranText> Function() quran = loadQuranText,
}) async {
  final day = settings.dayKeyAt(now);
  final remote = (await readRemote(db)).at(now);
  final wird = resolveMyWird(content, await db.myWird());
  final counts = {for (final c in await db.myWirdCountsOn(day)) c.dhikrId: c};
  String? firstReview;
  for (final card in await db.select(db.memoCards).get()) {
    if (content.byId(card.dhikrId) == null) continue;
    if (firstReview == null || card.dueDay.compareTo(firstReview) < 0) {
      firstReview = card.dueDay;
    }
  }
  // The text is only read when a reminder of a khatma is wanted.
  final khatma = settings.khatmaReminder.enabled
      ? await khatmaDue(db, settings, now, quran)
      : null;
  return ReminderFacts(
    hijri: remote.hijri,
    recordedAdhan: remote.switches[RemoteFeature.adhan]?.on ?? true,
    khatmaFrom: khatma?.from,
    khatmaDone: khatma?.done ?? false,
    quranReadToday:
        settings.quranReminder.enabled &&
        (await (db.select(
          db.quranReadingDays,
        )..where((r) => r.day.equals(day))).get()).isNotEmpty,
    completed: await db.completedOn(day),
    myWirdSize: wird.length,
    myWirdFinished: wird.every((e) {
      final count = counts[e.dhikr.id];
      return count != null && (count.skipped || count.count >= e.times);
    }),
    firstReviewDay: firstReview,
    seed: Rotation.parse(await db.readValue(rotationKey))?.seed ?? 0,
  );
}

/// The after-prayer adhkar, some minutes after [prayer].
class AfterPrayerDue {
  const AfterPrayerDue(this.prayer);

  final PrayerTime prayer;
}

class MyWirdDue {
  const MyWirdDue();
}

class ReviewsDue {
  const ReviewsDue();
}

class KhatmaDue {
  const KhatmaDue();
}

/// The daily reading of the Quran.
class QuranDue {
  const QuranDue();
}

class Planned {
  const Planned(this.id, this.at, this.source);

  final int id;

  /// Local time.
  final DateTime at;

  /// A [PlannedPrayer], [PlannedSeason], [PlannedFasting], [PlannedReminder],
  /// [PlannedAgain], [AfterPrayerDue],
  /// [MyWirdDue], [ReviewsDue], [KhatmaDue], [QuranDue], [PlannedShare],
  /// [PlannedMessage], [PlannedNudge] or, on an iPhone, [VoiceDue].
  final Object source;
}

/// Every notification from yesterday to the end of the planned days, soonest
/// first, those already due too.
List<Planned> planAll({
  required DateTime now,
  required AppSettings settings,
  required ContentLibrary content,
  required ReminderFacts facts,
}) {
  if (settings.muted) return const [];
  final today = settings.dayKeyAt(now);
  bool doneToday(WirdKind kind, DateTime at) =>
      facts.completed.contains(kind) && settings.dayKeyAt(at) == today;

  final items = <Planned>[
    for (final p in allPrayerAlerts(
      now,
      settings,
      recordings: facts.recordedAdhan,
    ))
      Planned(p.id, p.at, p),
    for (final s in allSeasonReminders(
      now,
      settings,
      hijriShift(settings, facts.hijri),
    ))
      Planned(s.id, s.at, s),
    for (final f in allFastingReminders(
      now,
      settings,
      hijriShift(settings, facts.hijri),
    ))
      Planned(f.id, f.at, f),
    for (final r in planReminders(
      now: now,
      settings: settings,
      completedToday: const {},
      content: content,
      past: true,
    )) ...[
      Planned(r.id, r.at, r),
      if (againAfter(r, settings) case final again?)
        // Done or not by the day of the first one, also after midnight.
        if (!doneToday(r.kind, r.at)) Planned(again.id, again.at, again),
    ],
    ..._afterPrayers(now, settings, content),
    ..._daily(
      now,
      settings.myWirdReminder,
      _myWirdBase,
      const MyWirdDue(),
      (key) => facts.myWirdSize > 0 && !(facts.myWirdFinished && key == today),
    ),
    ..._daily(
      now,
      settings.memorizeReminder,
      _memoBase,
      const ReviewsDue(),
      (key) =>
          facts.firstReviewDay != null &&
          facts.firstReviewDay!.compareTo(key) <= 0,
    ),
    ..._khatma(now, settings, facts.khatmaFrom, facts.khatmaDone),
    ..._daily(
      now,
      settings.quranReminder,
      _quranBase,
      const QuranDue(),
      (key) => !(facts.quranReadToday && key == today),
      ids: _quranIdDays,
    ),
    for (final s in allShares(now, settings, content)) Planned(s.id, s.at, s),
    for (final m in allMessages(
      now,
      settings,
      content,
      facts.completed,
      facts.seed,
    ))
      Planned(m.id, m.at, m),
    for (final n in planNudges(
      now: now,
      settings: settings,
      content: content,
      seed: facts.seed,
      past: true,
    ))
      Planned(n.id, n.at, n),
  ];
  final spaced = _spaced(items);
  return [
    // An iPhone says the dhikr by notifications of this plan; Android has an
    // alarm of its own. It gives way to all the others and moves none of them.
    if (isIOS)
      for (final item in planVoice(
        now: now,
        settings: settings,
        content: content,
      ))
        if (spaced.every(
          (o) => o.at.difference(item.at).abs() >= notificationGap,
        ))
          item,
    for (final item in spaced)
      // Dropped only now, so that finishing a wird moves nothing else.
      if (switch (item.source) {
        final PlannedReminder r => !doneToday(r.kind, item.at),
        _ => true,
      })
        item,
  ]..sort((a, b) => a.at.compareTo(b.at));
}

/// An iPhone keeps at most this many notifications waiting and drops the rest
/// without a word.
const iosPendingLimit = 64;

/// What is left free of it: a snoozed reminder for each timed wird, the delayed
/// test and one to spare.
const iosPlanLimit = iosPendingLimit - 8;

/// Everything else of so long comes before a spoken dhikr.
const _beforeVoice = Duration(days: 2);

/// The soonest [limit] of [plan], which is sorted soonest first. The rest is
/// planned when the app is next opened.
///
/// A spoken dhikr is ranked last: it takes what the others of the next two days
/// leave, and no more than a third while there are others further ahead.
List<Planned> soonest(List<Planned> plan, int? limit) {
  if (limit == null || plan.length <= limit) return plan;
  final voice = [
    for (final item in plan)
      if (item.source is VoiceDue) item,
  ];
  if (voice.isEmpty) return plan.sublist(0, limit);
  final until = plan.first.at.add(_beforeVoice);
  final near = <Planned>[];
  final later = <Planned>[];
  for (final item in plan) {
    if (item.source is! VoiceDue) {
      (item.at.isBefore(until) ? near : later).add(item);
    }
  }
  final first = near.take(limit).toList();
  final room = limit - first.length;
  final said = voice
      .take(min(room, max(limit ~/ 3, room - later.length)))
      .toList();
  return [...first, ...later.take(room - said.length), ...said]
    ..sort((a, b) => a.at.compareTo(b.at));
}

/// The ones still to come.
List<Planned> upcoming(List<Planned> plan, DateTime now) => [
  for (final item in plan)
    if (item.at.isAfter(now)) item,
];

/// The ids that are due but may not have been delivered yet.
Set<int> lateIds(List<Planned> plan, DateTime now) => {
  for (final item in plan)
    if (!item.at.isAfter(now) && now.difference(item.at) < notificationLateness)
      item.id,
};

Iterable<Planned> _afterPrayers(
  DateTime now,
  AppSettings settings,
  ContentLibrary content,
) sync* {
  final city = settings.prayer;
  final after = settings.afterPrayer;
  if (city == null || !after.enabled || !content.has(WirdKind.afterPrayer)) {
    return;
  }
  for (var i = -1; i < extraDays; i++) {
    final date = DateTime(now.year, now.month, now.day + i);
    final base =
        _afterBase + daysBetween('2000-01-01', dayKey(date)) % _afterIdDays * 5;
    final times = city.timesOn(date);
    for (final (slot, prayer) in PrayerAlerts.allPrayers.indexed) {
      yield Planned(
        base + slot,
        times[prayer]!.add(Duration(minutes: after.value)),
        AfterPrayerDue(prayer),
      );
    }
  }
}

/// When the reminder of the khatma comes next, if it is on. [from] and [done]
/// are as in [ReminderFacts].
DateTime? nextKhatmaReminder(
  DateTime now,
  AppSettings settings, {
  required String from,
  required bool done,
}) => [
  for (final item in _khatma(now, settings, from, done))
    if (item.at.isAfter(now)) item.at,
].firstOrNull;

/// The one reminder a day of the khatma, at its time or after its prayer.
Iterable<Planned> _khatma(
  DateTime now,
  AppSettings settings,
  String? from,
  bool done,
) sync* {
  final reminder = settings.khatmaReminder;
  if (!reminder.enabled || from == null) return;
  final today = settings.dayKeyAt(now);
  final city = settings.prayer;
  for (var i = -1; i < extraDays; i++) {
    final date = DateTime(now.year, now.month, now.day + i);
    final prayer = reminder.prayer;
    final at = city != null && prayer != null
        ? city.timesOn(date)[prayer]!.add(Duration(minutes: reminder.offset))
        : DateTime(
            date.year,
            date.month,
            date.day,
            reminder.minute ~/ 60,
            reminder.minute % 60,
          );
    final key = settings.dayKeyAt(at);
    if (key.compareTo(from) < 0 || done && key == today) continue;
    final id = _khatmaBase + daysBetween('2000-01-01', dayKey(date)) % _idDays;
    yield Planned(id, at, const KhatmaDue());
  }
}

/// A reminder at the same time every day on which [wanted] says so.
Iterable<Planned> _daily(
  DateTime now,
  ExtraReminder reminder,
  int base,
  Object source,
  bool Function(String day) wanted, {
  int ids = _idDays,
}) sync* {
  if (!reminder.enabled) return;
  for (var i = -1; i < extraDays; i++) {
    // Built from calendar fields, so the wall-clock time survives DST changes.
    final at = DateTime(
      now.year,
      now.month,
      now.day + i,
      reminder.value ~/ 60,
      reminder.value % 60,
    );
    final key = dayKey(at);
    if (!wanted(key)) continue;
    yield Planned(base + daysBetween('2000-01-01', key) % ids, at, source);
  }
}

/// Which gives way to which. The prayers give way to nothing.
int _rank(Object source) => switch (source) {
  PlannedPrayer() => 0,
  PlannedSeason() => 1,
  PlannedReminder() || PlannedAgain() => 2,
  AfterPrayerDue() => 3,
  MyWirdDue() => 4,
  ReviewsDue() || KhatmaDue() || QuranDue() || PlannedFasting() => 5,
  PlannedShare() => 6,
  PlannedMessage() => 7,
  PlannedNudge(dhikr: null) => 8,
  _ => 9,
};

/// Held to their own minute, like the prayers: imsak counts down to fajr.
bool _isExact(Object source) =>
    source is PlannedPrayer ||
    source is PlannedSeason && source.kind == SeasonReminder.imsak;

/// Whether it stays out of the night, whatever time was chosen.
bool _keepsQuiet(Object source) => _rank(source) >= 6;

bool isQuietTime(DateTime at) {
  final minute = at.hour * 60 + at.minute;
  return minute >= quietFrom || minute < quietTo;
}

List<Planned> _spaced(List<Planned> items) {
  items.sort((a, b) {
    int rankOf(Planned p) => _isExact(p.source) ? 0 : _rank(p.source);
    final rank = rankOf(a).compareTo(rankOf(b));
    return rank != 0 ? rank : a.at.compareTo(b.at);
  });
  final gap = notificationGap.inMinutes;
  // Whole minutes since the epoch that are taken, or too near one.
  final blocked = <int>{};
  int minuteOf(DateTime at) => at.millisecondsSinceEpoch ~/ 60000;
  void take(DateTime at) {
    final minute = minuteOf(at);
    for (var d = -gap + 1; d < gap; d++) {
      blocked.add(minute + d);
    }
  }

  final prayerMinutes = <int>{};
  final result = <Planned>[];
  for (final item in items) {
    if (_isExact(item.source)) {
      var at = item.at;
      // Two alerts of the prayers may be close, never at the same minute.
      while (!prayerMinutes.add(minuteOf(at))) {
        at = at.add(const Duration(minutes: 1));
      }
      take(at);
      result.add(Planned(item.id, at, item.source));
      continue;
    }
    var wanted = item.at;
    final quiet = _keepsQuiet(item.source);
    if (quiet && isQuietTime(wanted)) {
      final early = wanted.hour * 60 + wanted.minute < quietTo;
      wanted = early
          ? DateTime(wanted.year, wanted.month, wanted.day, quietTo ~/ 60)
          : DateTime(wanted.year, wanted.month, wanted.day, 22, 55);
    }
    // One that comes before fajr or maghrib only moves earlier, never past it.
    final directions = item.source is PlannedSeason
        ? const [-1]
        : const [1, -1];
    DateTime? free() {
      for (final direction in directions) {
        for (
          var step = direction > 0 || directions.length == 1 ? 0 : 5;
          step <= _reach;
          step += 5
        ) {
          final at = wanted.add(Duration(minutes: step * direction));
          if (quiet && isQuietTime(at)) continue;
          if (!blocked.contains(minuteOf(at))) return at;
        }
      }
      return null;
    }

    var at = free();
    if (at == null) {
      // A wird is never lost; the rest can wait for another day.
      if (quiet) continue;
      at = wanted;
    }
    take(at);
    result.add(Planned(item.id, at, item.source));
  }
  return result;
}
