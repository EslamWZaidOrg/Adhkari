import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/reminder_kinds.dart';
import 'package:adhkari/features/reminders/reminder_planner.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

/// Everything on, with a city: the most the app can plan.
AppSettings _all({int perDay = 8}) {
  final many = withPreset(
    AppSettings(prayer: cairo),
    ReminderPreset.many,
    devContent,
  );
  return many.copyWith(nudges: many.nudges.copyWith(perDay: perDay));
}

const _facts = ReminderFacts(
  myWirdSize: 3,
  firstReviewDay: '2026-01-01',
  seed: 5,
);

List<Planned> _plan(
  AppSettings settings, {
  DateTime? now,
  ReminderFacts facts = _facts,
}) {
  final at = now ?? DateTime(2026, 3, 10, 0, 1);
  return upcoming(
    planAll(now: at, settings: settings, content: devContent, facts: facts),
    at,
  );
}

Set<int> _minutes(Iterable<Planned> plan) => {
  for (final p in plan) p.at.millisecondsSinceEpoch ~/ 60000,
};

void main() {
  test('every kind is planned, well below the limit of Android', () {
    for (final perDay in NudgeSettings.perDayChoices) {
      final plan = _plan(_all(perDay: perDay));
      // Room is left for the snoozed ones and the tests.
      expect(plan.length, lessThan(400 - 5));
      expect({for (final p in plan) p.id}.length, plan.length);
      expect(plan.every((p) => isPlannedId(p.id)), isTrue);
    }
    final types = {for (final p in _plan(_all())) p.source.runtimeType};
    expect(types.length, 8);
  });

  test('nothing at the same minute, ten between the others, quiet nights', () {
    // Across the change of clocks too: run with TZ=Africa/Cairo.
    for (final from in [DateTime(2026, 3, 10), DateTime(2026, 4, 20)]) {
      final plan = _plan(_all(), now: from.add(const Duration(minutes: 1)));
      expect(_minutes(plan).length, plan.length);
      final others = [
        for (final p in plan)
          if (p.source is! PlannedPrayer) p.at,
      ];
      for (var i = 0; i < others.length; i++) {
        if (i > 0) {
          expect(
            others[i].difference(others[i - 1]),
            greaterThanOrEqualTo(notificationGap),
          );
        }
      }
      for (final p in plan) {
        if (p.source is PlannedPrayer ||
            p.source is PlannedReminder ||
            p.source is AfterPrayerDue ||
            p.source is MyWirdDue ||
            p.source is ReviewsDue) {
          continue;
        }
        expect(isQuietTime(p.at), isFalse, reason: '${p.source} ${p.at}');
      }
    }
  });

  test('a time chosen in the night is kept only for a wird', () {
    final base = _all(perDay: 1);
    final night = base.copyWith(
      message: const AppMessage(minute: 2 * 60),
      pictures: base.pictures.withSlot(null, minute: 23 * 60 + 30),
      myWirdReminder: const ExtraReminder(23 * 60 + 30, enabled: true),
    );
    final plan = _plan(night);
    expect(plan.where((p) => p.source is MyWirdDue).first.at.hour, 23);
    for (final p in plan) {
      if (p.source is PlannedPrayer ||
          p.source is MyWirdDue ||
          p.source is ReviewsDue ||
          p.source is PlannedReminder ||
          p.source is AfterPrayerDue) {
        continue;
      }
      expect(isQuietTime(p.at), isFalse);
    }
  });

  test('before the prayer and at its time, each with its own switch', () {
    final city = AppSettings(
      prayer: cairo,
      prayerAlerts: const PrayerAlerts(enabled: true),
    );
    final day = DateTime(2026, 3, 10);
    final asr = cairo.timesOn(day)[PrayerTime.asr]!;
    final alerts = [
      for (final p in planPrayers(now: day, settings: city))
        if (p.prayer == PrayerTime.asr && dayKey(p.time) == dayKey(day)) p,
    ];
    expect(alerts.map((p) => p.at), [
      asr.subtract(const Duration(minutes: 15)),
      asr,
    ]);
    expect(alerts.map((p) => p.early), [true, false]);

    for (final (early, atTime, count) in [
      (true, false, 5),
      (false, true, 5),
      (false, false, 0),
    ]) {
      final plan = planPrayers(
        now: day,
        settings: city.copyWith(
          prayerAlerts: city.prayerAlerts.withAlerts(
            early: early,
            atTime: atTime,
          ),
        ),
      );
      expect(plan.length, count * prayerDays);
    }
  });

  test('the old single alert becomes both', () {
    for (final (old, before) in [(0, 15), (10, 10), (30, 30)]) {
      final read = PrayerAlerts.fromJson({
        'enabled': true,
        'prayers': ['fajr'],
        'before': old,
      });
      expect((read.enabled, read.early, read.atTime), (true, true, true));
      expect(read.before, before);
    }
  });

  test('the old flag of the offer is read as the first version', () {
    final json = const AppSettings().toJson();
    expect(
      AppSettings.fromJson({...json, 'remindersAsked': true}).offerSeen,
      1,
    );
    expect(
      AppSettings.fromJson({...json, 'remindersAsked': false}).offerSeen,
      0,
    );
    expect(AppSettings.fromJson({...json, 'remindersAsked': 'x'}).offerSeen, 0);
    expect(AppSettings.fromJson({...json, 'remindersAsked': 2}).offerSeen, 2);
  });

  test('the new reminders survive and damaged values fall back', () {
    const chosen = AppSettings(
      afterPrayer: ExtraReminder(30, enabled: true),
      myWirdReminder: ExtraReminder(600, enabled: true),
      memorizeReminder: ExtraReminder(700),
    );
    final back = AppSettings.fromJson(chosen.toJson());
    expect(back.toJson(), chosen.toJson());
    final damaged = AppSettings.fromJson({
      ...chosen.toJson(),
      'afterPrayer': 'x',
      'myWirdReminder': {'enabled': 1, 'value': -3},
    });
    expect(damaged.afterPrayer.value, 10);
    expect(damaged.myWirdReminder.enabled, isFalse);
    expect(damaged.myWirdReminder.value, 19 * 60);
  });

  test('after the prayers, only with a city', () {
    const after = ExtraReminder(20, enabled: true);
    final day = DateTime(2026, 3, 10);
    final plan = _plan(
      AppSettings(prayer: cairo, afterPrayer: after),
      now: day,
    );
    expect(plan.length, 5 * extraDays);
    expect(
      plan.first.at,
      cairo.timesOn(day)[PrayerTime.fajr]!.add(const Duration(minutes: 20)),
    );
    expect(_plan(const AppSettings(afterPrayer: after)), isEmpty);
  });

  test('my wird only with adhkar and unfinished, reviews only when due', () {
    const settings = AppSettings(
      myWirdReminder: ExtraReminder(19 * 60, enabled: true),
      memorizeReminder: ExtraReminder(21 * 60, enabled: true),
    );
    final now = DateTime(2026, 3, 10, 8);
    int count<T>(ReminderFacts facts) => _plan(
      settings,
      now: now,
      facts: facts,
    ).where((p) => p.source is T).length;
    expect(count<MyWirdDue>(const ReminderFacts()), 0);
    expect(count<ReviewsDue>(const ReminderFacts()), 0);
    expect(count<MyWirdDue>(const ReminderFacts(myWirdSize: 2)), extraDays);
    expect(
      count<MyWirdDue>(
        const ReminderFacts(myWirdSize: 2, myWirdFinished: true),
      ),
      extraDays - 1,
    );
    expect(
      count<ReviewsDue>(const ReminderFacts(firstReviewDay: '2026-03-12')),
      extraDays - 2,
    );
  });

  test('finishing a wird drops today and moves nothing else', () {
    final now = DateTime(2026, 3, 10, 8);
    final before = _plan(_all(), now: now);
    final after = _plan(
      _all(),
      now: now,
      facts: const ReminderFacts(
        completed: {WirdKind.evening},
        myWirdSize: 3,
        firstReviewDay: '2026-01-01',
        seed: 5,
      ),
    );
    final gone = {for (final p in before) p.id}
        .difference({for (final p in after) p.id});
    expect(gone, {reminderId(WirdKind.evening, now)});
    final times = {for (final p in before) p.id: p.at};
    for (final p in after) {
      expect(p.at, times[p.id]);
    }
  });

  test('planning again the same day keeps every id and time', () {
    final first = _plan(_all(), now: DateTime(2026, 3, 10, 0, 1));
    final later = DateTime(2026, 3, 10, 13);
    final again = _plan(_all(), now: later);
    final times = {for (final p in first) p.id: p.at};
    for (final p in again) {
      expect(p.at, times[p.id] ?? p.at);
    }
  });

  test('a late one of any kind is left to arrive', () {
    final now = DateTime(2026, 3, 10, 0, 1);
    final settings = _all();
    for (final due in _plan(settings, now: now).take(12)) {
      final later = due.at.add(const Duration(minutes: 20));
      final all = planAll(
        now: later,
        settings: settings,
        content: devContent,
        facts: _facts,
      );
      expect(lateIds(all, later), contains(due.id), reason: '${due.source}');
    }
  });

  test('the three ready choices', () {
    final base = AppSettings(prayer: cairo);
    for (final preset in ReminderPreset.values) {
      final chosen = withPreset(base, preset, devContent);
      expect(presetOf(chosen, devContent), preset);
    }
    final many = withPreset(base, ReminderPreset.many, devContent);
    expect(availableKinds(devContent).every((k) => isKindOn(many, k)), isTrue);
    expect(many.nudges.perDay, 3);
    expect(presetOf(base, devContent), isNull);
    expect(
      presetOf(withKind(many, ReminderKind.friday, false), devContent),
      isNull,
    );
    expect(mostKindsOn(many, devContent), isTrue);
    expect(mostKindsOn(base, devContent), isFalse);
    expect(
      _plan(withPreset(base, ReminderPreset.few, devContent)).length,
      lessThan(_plan(many).length ~/ 2),
    );
  });
}
