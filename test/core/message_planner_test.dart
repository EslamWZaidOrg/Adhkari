import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/message_planner.dart';
import 'package:adhkari/features/reminders/nudge_planner.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/reminder_planner.dart';
import 'package:adhkari/features/reminders/share_planner.dart';
import 'package:adhkari/features/share_today/share_pick.dart';
import 'package:adhkari/features/suggestions/suggestion_pool.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

List<PlannedMessage> _plan(
  AppSettings settings, {
  DateTime? now,
  Set<WirdKind> completed = const {},
}) => planMessages(
  now: now ?? DateTime(2026, 3, 10, 0, 1),
  settings: settings,
  content: devContent,
  completedToday: completed,
  seed: 5,
);

/// Everything on: the most the app can schedule.
AppSettings _all() => AppSettings(
  prayer: cairo,
  message: const AppMessage(),
  prayerAlerts: const PrayerAlerts(enabled: true),
  reminders: {
    for (final MapEntry(key: kind, value: r)
        in AppSettings.defaultReminders.entries)
      kind: r.copyWith(enabled: true),
  },
  nudges: const NudgeSettings(enabled: true, perDay: 5, friday: true),
  pictures: const SharePictures(daily: true, thursday: true, friday: true),
);

void main() {
  test('one a day about noon, a week ahead', () {
    final plan = _plan(const AppSettings(message: AppMessage()));
    expect(plan.length, messageDays);
    expect({for (final m in plan) dayKey(m.at)}.length, messageDays);
    expect({for (final m in plan) m.id}.length, messageDays);
    for (final m in plan) {
      expect((m.at.hour, m.at.minute), (12, 0));
      expect(isMessageId(m.id), isTrue);
      expect(isNudgeId(m.id) || isShareId(m.id) || isPrayerId(m.id), isFalse);
    }
  });

  test('nothing when muted or off', () {
    expect(_plan(const AppSettings(muted: true)), isEmpty);
    expect(
      _plan(const AppSettings(message: AppMessage(enabled: false))),
      isEmpty,
    );
  });

  test('every third day is about the waiting wird of that hour', () {
    final plan = _plan(const AppSettings(message: AppMessage()));
    final wirds = [for (final m in plan) ?m.wird];
    expect(wirds.length, inInclusiveRange(2, 3));
    expect(wirds.toSet(), {WirdKind.morning});
    for (final m in plan) {
      expect((m.dhikr == null) != (m.wird == null), isTrue);
    }
    final evening = _plan(
      const AppSettings(message: AppMessage(minute: 19 * 60)),
    );
    expect({for (final m in evening) ?m.wird}, {WirdKind.evening});
    // At night no wird is waiting.
    expect(
      _plan(const AppSettings(message: AppMessage(minute: 60)))
          .where((m) => m.wird != null),
      isEmpty,
    );
  });

  test('a wird finished today is not called waiting today', () {
    final first = _plan(const AppSettings(message: AppMessage()))
        .firstWhere((m) => m.wird != null);
    final morning = DateTime(first.at.year, first.at.month, first.at.day, 9);
    final waiting = _plan(
      const AppSettings(message: AppMessage()),
      now: morning,
    ).first;
    expect(waiting.wird, WirdKind.morning);
    final done = _plan(
      const AppSettings(message: AppMessage()),
      now: morning,
      completed: {WirdKind.morning},
    );
    expect(done.first.wird, isNull);
    expect(done.first.dhikr, isNotNull);
    // Another day of the plan is not touched by what was done today.
    expect(done.where((m) => m.wird != null), isNotEmpty);
  });

  test('the text is a dhikr or a supplication, not said elsewhere', () {
    final settings = _all();
    final now = DateTime(2026, 3, 10, 0, 1);
    final nudges = planNudges(
      now: now,
      settings: settings,
      content: devContent,
      seed: 5,
    );
    final pool = dailySharePool(devContent);
    for (final m in _plan(settings, now: now)) {
      final dhikr = m.dhikr;
      if (dhikr == null) continue;
      expect(suggestionTypeOf(dhikr), isNot(SuggestionType.hadith));
      final key = dayKey(m.at);
      expect(dhikr.id, isNot(dailyShare(pool, key)!.id));
      expect([
        for (final n in nudges)
          if (dayKey(n.at) == key) n.dhikr?.id,
      ], isNot(contains(dhikr.id)));
    }
  });

  test('keeps an hour away from every other notification', () {
    final now = DateTime(2026, 3, 10, 0, 1);
    for (final minute in [6 * 60, 12 * 60, 17 * 60, 20 * 60]) {
      final settings = _all().copyWith(message: AppMessage(minute: minute));
      final others = [
        for (final r in planReminders(
          now: now,
          settings: settings,
          completedToday: const {},
          content: devContent,
        ))
          r.at,
        for (final p in planPrayers(now: now, settings: settings)) p.at,
        for (final s in planShares(
          now: now,
          settings: settings,
          content: devContent,
        ))
          s.at,
        for (final n in planNudges(
          now: now,
          settings: settings,
          content: devContent,
          seed: 5,
        ))
          n.at,
      ];
      final plan = _plan(settings, now: now);
      for (final m in plan) {
        for (final other in others) {
          expect(
            m.at.difference(other).abs(),
            greaterThanOrEqualTo(messageSpacing),
            reason: '$minute: ${m.at} and $other',
          );
        }
      }
    }
  });

  test('the same times when planned again later in the day', () {
    final settings = _all();
    final early = _plan(settings);
    final later = _plan(settings, now: DateTime(2026, 3, 10, 11));
    for (final m in later) {
      final same = early.where((e) => e.id == m.id);
      if (same.isEmpty) continue;
      expect(same.single.at, m.at);
      expect(same.single.dhikr?.id, m.dhikr?.id);
    }
  });

  test('by default at most three a day beyond wirds and prayers', () {
    // What the offer of reminders turns on.
    const settings = AppSettings(
      nudges: NudgeSettings(enabled: true),
      pictures: SharePictures(daily: true, thursday: true, friday: true),
    );
    final now = DateTime(2026, 3, 10, 0, 1);
    final days = [
      for (final n in planNudges(
        now: now,
        settings: settings,
        content: devContent,
        seed: 5,
      ))
        dayKey(n.at),
      for (final s in planShares(
        now: now,
        settings: settings,
        content: devContent,
      ))
        dayKey(s.at),
      for (final m in _plan(settings, now: now)) dayKey(m.at),
    ];
    for (final day in days.toSet()) {
      expect(days.where((d) => d == day).length, lessThanOrEqualTo(3));
    }
  });

  test('all of the app together stays far under 500 alarms', () {
    final settings = _all();
    final now = DateTime(2026, 3, 10, 0, 1);
    final count =
        planReminders(
          now: now,
          settings: settings,
          completedToday: const {},
          content: devContent,
        ).length +
        planPrayers(now: now, settings: settings).length +
        planShares(now: now, settings: settings, content: devContent).length +
        planNudges(
          now: now,
          settings: settings,
          content: devContent,
          seed: 5,
        ).length +
        _plan(settings, now: now).length;
    expect(count, lessThan(400));
  });

  test('keeps its clock time across both daylight saving changes', () {
    // Egypt moves its clocks on the last Friday of April and after the last
    // Thursday of October. Run with TZ=Africa/Cairo.
    for (final from in [DateTime(2026, 4, 21), DateTime(2026, 10, 26)]) {
      final plan = _plan(const AppSettings(message: AppMessage()), now: from);
      expect(plan.length, messageDays);
      for (final (i, m) in plan.indexed) {
        expect(
          dayKey(m.at),
          dayKey(DateTime(from.year, from.month, from.day + i)),
        );
        expect((m.at.hour, m.at.minute), (12, 0));
      }
      expect({for (final m in plan) m.id}.length, messageDays);
    }
  });

  test('due notes that may still arrive are kept', () {
    final at = _plan(const AppSettings(message: AppMessage())).first;
    Set<int> late(DateTime now) => lateMessageIds(
      now: now,
      settings: const AppSettings(message: AppMessage()),
      content: devContent,
      seed: 5,
    );
    expect(late(at.at.add(const Duration(minutes: 20))), {at.id});
    expect(late(at.at.add(const Duration(hours: 2))), isEmpty);
  });

  test('the setting survives and damaged values fall back', () {
    const chosen = AppSettings(
      message: AppMessage(enabled: false, minute: 9 * 60),
    );
    final back = AppSettings.fromJson(chosen.toJson()).message;
    expect((back.enabled, back.minute), (false, 9 * 60));
    final damaged = AppMessage.fromJson(const {'enabled': 'x', 'minute': -1});
    expect((damaged.enabled, damaged.minute), (true, 12 * 60));
  });

  test('two dhikr a day from before the note become one, once', () {
    final old = const AppSettings(
      nudges: NudgeSettings(enabled: true, perDay: 2),
    ).toJson()..remove('message');
    expect(AppSettings.fromJson(old).nudges.perDay, 1);
    // Chosen since the note exists, so it stays.
    final chosen = const AppSettings(
      nudges: NudgeSettings(enabled: true, perDay: 2),
    ).toJson();
    expect(AppSettings.fromJson(chosen).nudges.perDay, 2);
  });

  test('only who accepted reminders hears the note', () {
    expect(_plan(const AppSettings()), isEmpty);
    bool afterUpdate(AppSettings old) =>
        AppSettings.fromJson(old.toJson()..remove('message')).message.enabled;
    expect(afterUpdate(const AppSettings()), isFalse);
    expect(
      afterUpdate(const AppSettings(nudges: NudgeSettings(enabled: true))),
      isTrue,
    );
  });
}
