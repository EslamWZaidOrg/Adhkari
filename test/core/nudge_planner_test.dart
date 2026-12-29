import 'dart:convert';

import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/nudge_planner.dart';
import 'package:adhkari/features/reminders/reminder_planner.dart';
import 'package:adhkari/features/suggestions/suggestion_pool.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

AppSettings _on({
  int perDay = 3,
  int from = 10 * 60,
  int to = 21 * 60,
  Set<SuggestionType>? types,
  bool friday = false,
  bool muted = false,
  Map<WirdKind, ReminderSetting> reminders = AppSettings.defaultReminders,
}) => AppSettings(
  muted: muted,
  reminders: reminders,
  nudges: NudgeSettings(
    enabled: true,
    perDay: perDay,
    from: from,
    to: to,
    types: types ?? const {...SuggestionType.values},
    friday: friday,
  ),
);

List<PlannedNudge> _plan(AppSettings settings, {DateTime? now, int seed = 5}) =>
    planNudges(
      now: now ?? DateTime(2026, 3, 10, 0, 1),
      settings: settings,
      content: devContent,
      seed: seed,
    );

int _minuteOfDay(DateTime at) => at.hour * 60 + at.minute;

void main() {
  test('plans seven days inside the window', () {
    for (final perDay in NudgeSettings.perDayChoices) {
      final plan = _plan(_on(perDay: perDay));
      expect(plan.length, perDay * nudgeDays, reason: '$perDay a day');
      expect(plan.length + 2, lessThan(60));
      for (final n in plan) {
        expect(_minuteOfDay(n.at), inInclusiveRange(10 * 60, 21 * 60));
      }
      final perDate = <String, int>{};
      for (final n in plan) {
        perDate.update(dayKey(n.at), (c) => c + 1, ifAbsent: () => 1);
      }
      expect(perDate.length, nudgeDays);
      expect(perDate.values.toSet(), {perDay});
    }
  });

  test('plans nothing in the past', () {
    final now = DateTime(2026, 3, 10, 18);
    final plan = _plan(_on(perDay: 5), now: now);
    expect(plan.every((n) => n.at.isAfter(now)), isTrue);
    expect(plan.length, lessThan(5 * nudgeDays));
  });

  test('the times vary from day to day but not from plan to plan', () {
    final plan = _plan(_on(perDay: 1));
    expect({for (final n in plan) _minuteOfDay(n.at)}.length, greaterThan(1));
    final later = _plan(_on(perDay: 1), now: DateTime(2026, 3, 12, 0, 1));
    for (final n in later.where((n) => n.at.day < 17)) {
      final same = plan.singleWhere((p) => p.id == n.id);
      expect(same.at, n.at);
      expect(same.dhikr!.id, n.dhikr!.id);
    }
  });

  test('keeps away from the wird reminders', () {
    const reminders = {
      WirdKind.morning: ReminderSetting(enabled: true, minute: 11 * 60),
      WirdKind.evening: ReminderSetting(enabled: true, minute: 15 * 60 + 30),
      WirdKind.sleep: ReminderSetting(enabled: true, minute: 20 * 60),
    };
    final settings = _on(perDay: 5, reminders: reminders);
    final plan = _plan(settings);
    expect(plan, isNotEmpty);
    for (final n in plan) {
      for (final kind in WirdKind.timed) {
        expect(
          n.at.difference(settings.reminderOn(kind, n.at)).abs(),
          greaterThanOrEqualTo(nudgeSpacing),
          reason: '${n.at} ${kind.name}',
        );
      }
    }
    // A window that the reminders fill has no place left.
    expect(
      _plan(_on(from: 10 * 60 + 30, to: 11 * 60 + 30, reminders: reminders)),
      isEmpty,
    );
  });

  test('does not repeat a text and keeps to the chosen types', () {
    for (final type in SuggestionType.values) {
      final plan = _plan(_on(perDay: 2, types: {type}));
      expect(plan.map((n) => suggestionTypeOf(n.dhikr!)).toSet(), {type});
      expect(plan.map((n) => n.dhikr!.id).toSet().length, plan.length);
    }
    final plan = _plan(_on(perDay: 5));
    expect(plan.map((n) => n.dhikr!.id).toSet().length, plan.length);
  });

  test('ids never meet the ids of the other notifications', () {
    final others = {
      for (final kind in WirdKind.values) ...[
        ...reminderIds(kind),
        snoozeId(kind),
      ],
      990,
    };
    for (var day = 0; day < 30; day++) {
      final plan = _plan(
        _on(perDay: 5, friday: true),
        now: DateTime(2026, 3, 1 + day, 0, 1),
      );
      final ids = plan.map((n) => n.id).toList();
      expect(ids.toSet().length, ids.length);
      expect(ids.every(isNudgeId), isTrue);
      expect(others.where(isNudgeId), isEmpty);
    }
  });

  test('Friday has one reminder with no text of its own', () {
    final settings = const AppSettings(
      nudges: NudgeSettings(friday: true, fridayMinute: 9 * 60),
    );
    final plan = _plan(settings);
    expect(plan.single.at.weekday, DateTime.friday);
    expect(plan.single.at.hour, 9);
    expect(plan.single.dhikr, isNull);
  });

  test('the master switch stops everything and keeps the choices', () {
    final settings = _on(
      muted: true,
      friday: true,
      reminders: const {
        WirdKind.morning: ReminderSetting(enabled: true, minute: 360),
        WirdKind.evening: ReminderSetting(minute: 1020),
        WirdKind.sleep: ReminderSetting(minute: 1320),
      },
    );
    expect(_plan(settings), isEmpty);
    expect(
      planReminders(
        now: DateTime(2026, 3, 10),
        settings: settings,
        completedToday: const {},
        content: devContent,
      ),
      isEmpty,
    );
    expect(settings.nudges.enabled, isTrue);
  });

  test('nothing is planned until it is turned on', () {
    expect(_plan(const AppSettings()), isEmpty);
  });

  // Egypt changes its clocks on the last Friday of April and the last
  // Thursday of October. Run with TZ=Africa/Cairo to cross them.
  test('keeps the wall-clock window across daylight saving', () {
    for (final start in [DateTime(2026, 4, 21), DateTime(2026, 10, 26)]) {
      final plan = _plan(_on(perDay: 5, friday: true), now: start);
      expect(plan.where((n) => n.dhikr != null).length, 5 * nudgeDays);
      for (final n in plan.where((n) => n.dhikr != null)) {
        expect(_minuteOfDay(n.at), inInclusiveRange(10 * 60, 21 * 60));
      }
      expect({for (final n in plan) dayKey(n.at)}.length, nudgeDays);
    }
  });

  test('payloads lead where they should', () {
    for (final kind in WirdKind.values) {
      final target = NotificationTarget.parse(kind.category);
      expect((target! as WirdTarget).kind, kind);
    }
    final dhikr =
        NotificationTarget.parse(NotificationTarget.dhikrPayload('a-b'))!
            as DhikrTarget;
    expect((dhikr.id, dhikr.share), ('a-b', false));
    final shared =
        NotificationTarget.parse('dhikr:x', actionId: shareActionId)!
            as DhikrTarget;
    expect(shared.share, isTrue);
    for (final chapter in Chapter.values) {
      final target = NotificationTarget.parse(
        NotificationTarget.chapterPayload(chapter),
      );
      expect((target! as ChapterTarget).chapter, chapter);
    }
    expect(NotificationTarget.parse(null), isNull);
    for (final unknown in ['test', 'chapter:none', 'x:y', 'dhikr']) {
      expect(NotificationTarget.parse(unknown), isA<HomeTarget>());
    }
  });

  group('settings', () {
    test('keep the new choices through a round trip', () {
      const settings = AppSettings(
        welcome: WelcomeMode.daily,
        muted: true,
        nudgeOfferDone: true,
        nudges: NudgeSettings(
          enabled: true,
          perDay: 5,
          from: 600,
          to: 900,
          types: {SuggestionType.hadith},
          friday: true,
          fridayMinute: 700,
        ),
      );
      final restored = AppSettings.fromJson(
        jsonDecode(jsonEncode(settings.toJson())) as Map<String, dynamic>,
      );
      expect(restored.toJson(), settings.toJson());
    });

    test('fall back when a value is damaged', () {
      final settings = AppSettings.fromJson({
        'welcome': 7,
        'muted': 'yes',
        'nudges': {
          'enabled': 'yes',
          'perDay': 40,
          'from': 1200,
          'to': 100,
          'types': ['nothing'],
          'fridayMinute': -1,
        },
      });
      expect(settings.welcome, WelcomeMode.always);
      expect(settings.muted, isFalse);
      expect(settings.nudges.toJson(), const NudgeSettings().toJson());
      expect(AppSettings.fromJson({'nudges': 3}).nudges.enabled, isFalse);
    });
  });
}
