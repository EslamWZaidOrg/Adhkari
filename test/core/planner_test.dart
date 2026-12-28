import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/wird_planner.dart';
import 'package:adhkari/features/memorize/review_schedule.dart';
import 'package:adhkari/features/reminders/reminder_planner.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

Dhikr _dhikr(int order, {int words = 10, int repeat = 1, int? priority}) =>
    Dhikr(
      id: 'd$order',
      kinds: const {WirdKind.morning, WirdKind.evening, WirdKind.sleep},
      order: order,
      text: List.filled(words, 'كلمة').join(' '),
      repeat: repeat,
      reviewed: true,
      priority: priority,
    );

void main() {
  group('time-limited wird', () {
    test('counts words and repetitions', () {
      expect(
        readingTime(_dhikr(1, words: 10, repeat: 3), 0.5),
        const Duration(seconds: 15),
      );
    });

    test('takes the most important that fit, in reading order', () {
      final wird = [
        _dhikr(1, words: 60, priority: 3),
        _dhikr(2, words: 60, priority: 2),
        _dhikr(3, words: 60, priority: 1),
        _dhikr(4, words: 60),
      ];
      final picked = selectForTime(wird, const Duration(minutes: 2), 1);
      expect(picked.map((d) => d.id), ['d2', 'd3']);
      expect(picked.first.repeat, wird[1].repeat);
    });

    test('offers at least one dhikr, and nothing without priorities', () {
      expect(
        selectForTime([_dhikr(1, words: 999, priority: 1)], Duration.zero, 1),
        hasLength(1),
      );
      expect(canLimitTime([_dhikr(1)]), isFalse);
      expect(selectForTime([_dhikr(1)], const Duration(hours: 1), 1), isEmpty);
    });

    test('learns the pace slowly and ignores pauses', () {
      expect(adaptPace(0.6, 10, const Duration(minutes: 5)), 0.6);
      expect(adaptPace(0.6, 10, const Duration(milliseconds: 100)), 0.6);
      final faster = adaptPace(0.6, 10, const Duration(seconds: 4));
      expect(faster, inExclusiveRange(0.4, 0.6));
    });
  });

  group('spaced review', () {
    test('easy reviews are spread out over 1, 3, 7, 14, 30 days', () {
      var step = 0;
      final due = <String>[];
      for (var i = 0; i < 6; i++) {
        final r = nextReview(step: step, easy: true, today: '2026-01-01');
        step = r.step;
        due.add(r.dueDay);
      }
      expect(due, [
        '2026-01-02',
        '2026-01-04',
        '2026-01-08',
        '2026-01-15',
        '2026-01-31',
        '2026-01-31',
      ]);
    });

    test('a hard review starts over tomorrow', () {
      final r = nextReview(step: 4, easy: false, today: '2026-02-28');
      expect(r, (step: 0, dueDay: '2026-03-01'));
    });

    test('hiding levels', () {
      int hidden(HidingLevel level, int total) => [
        for (var i = 0; i < total; i++)
          if (isWordHidden(level, i, total)) i,
      ].length;
      expect(hidden(HidingLevel.none, 20), 0);
      expect(hidden(HidingLevel.quarter, 20), 5);
      expect(hidden(HidingLevel.half, 20), 10);
      expect(hidden(HidingLevel.allButFirst, 20), 19);
      expect(hidden(HidingLevel.quarter, 3), 1);
      expect(hidden(HidingLevel.allButFirst, 1), 0);
    });
  });

  group('reminders', () {
    final settings = AppSettings(
      reminders: {
        for (final kind in WirdKind.timed)
          kind: ReminderSetting(
            enabled: true,
            minute: AppSettings.defaultReminders[kind]!.minute,
          ),
      },
    );
    final all = ContentLibrary(version: 't', adhkar: [_dhikr(1)]);

    List<PlannedReminder> plan(
      DateTime now, {
      Set<WirdKind> completed = const {},
      AppSettings? s,
      ContentLibrary? content,
    }) => planReminders(
      now: now,
      settings: s ?? settings,
      completedToday: completed,
      content: content ?? all,
    );

    test('nothing is planned unless chosen', () {
      expect(plan(DateTime(2026, 3, 1), s: const AppSettings()), isEmpty);
    });

    test('one a day per wird at the chosen wall-clock time', () {
      final now = DateTime(2026, 4, 10, 12);
      final result = plan(now);
      expect(result.map((r) => r.id).toSet(), hasLength(result.length));
      for (final kind in WirdKind.timed) {
        final times = result.where((r) => r.kind == kind).toList();
        expect(times.map((r) => dayKey(r.at)).toSet(), hasLength(times.length));
        // Also holds across the April clock change with TZ=Africa/Cairo.
        for (final r in times) {
          expect(
            r.at.hour * 60 + r.at.minute,
            settings.reminders[kind]!.minute,
          );
          expect(r.at.isAfter(now), isTrue);
        }
      }
    });

    test('a completed wird gets no reminder today, but does tomorrow', () {
      final now = DateTime(2026, 3, 10, 16);
      final evening = plan(
        now,
        completed: {WirdKind.evening},
      ).where((r) => r.kind == WirdKind.evening);
      expect(evening.first.at, DateTime(2026, 3, 11, 17));
      expect(
        plan(now).firstWhere((r) => r.kind == WirdKind.evening).at,
        DateTime(2026, 3, 10, 17),
      );
    });

    test('a sleep reminder after midnight belongs to the previous day', () {
      final late = settings.copyWith(
        reminders: {
          ...settings.reminders,
          WirdKind.sleep: const ReminderSetting(enabled: true, minute: 30),
        },
      );
      final sleep = plan(
        DateTime(2026, 3, 10, 23),
        completed: {WirdKind.sleep},
        s: late,
      ).where((r) => r.kind == WirdKind.sleep);
      expect(sleep.first.at, DateTime(2026, 3, 12, 0, 30));
    });

    test('a wird without content has no reminder', () {
      expect(
        plan(
          DateTime(2026, 3, 10),
          content: ContentLibrary(
            version: 't',
            adhkar: [
              for (final kind in [WirdKind.morning, WirdKind.evening])
                ...devContent.of(kind),
            ],
          ),
        ).map((r) => r.kind).toSet(),
        {WirdKind.morning, WirdKind.evening},
      );
    });

    test('reminders follow the prayers of the city, day by day', () {
      const cairo = City(
        name: 'Cairo',
        nameAr: 'القاهرة',
        country: 'EGY',
        latitude: 30.05,
        longitude: 31.25,
      );
      final linked = settings.copyWith(
        prayer: PrayerSettings.forCity(cairo),
        reminders: {
          ...settings.reminders,
          WirdKind.morning: const ReminderSetting(
            enabled: true,
            minute: 0,
            prayer: PrayerTime.fajr,
            offset: 20,
          ),
        },
      );
      final now = DateTime(2026, 4, 10, 12);
      final morning = plan(
        now,
        s: linked,
      ).where((r) => r.kind == WirdKind.morning).toList();
      expect(morning.length, greaterThanOrEqualTo(reminderDays - 1));
      for (final r in morning) {
        final fajr = linked.prayer!.timesOn(r.at)[PrayerTime.fajr]!;
        expect(r.at.difference(fajr), const Duration(minutes: 20));
      }
      expect(morning.first.at, isNot(morning.last.at));
      // Without a city the fixed time counts again.
      final fixed = linked.withoutCity().reminderOn(WirdKind.morning, now);
      expect(fixed, DateTime(2026, 4, 10));
    });

    test('ids of reminders and snoozes never clash', () {
      final ids = [
        for (final kind in WirdKind.timed) ...[
          ...reminderIds(kind),
          snoozeId(kind),
        ],
      ];
      expect(ids.toSet(), hasLength(ids.length));
    });
  });
}
