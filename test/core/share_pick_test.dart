import 'dart:convert';
import 'dart:io';

import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/nudge_planner.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/reminder_planner.dart';
import 'package:adhkari/features/reminders/share_planner.dart';
import 'package:adhkari/features/share_today/share_pick.dart';
import 'package:adhkari/features/suggestions/suggestion_pool.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

final _pool = dailySharePool(devContent);
final _none = ContentLibrary(version: 't', adhkar: const []);
const _both = AppSettings(
  onboarded: true,
  pictures: SharePictures(thursday: true, friday: true),
);

/// A Thursday, and the Friday after it.
final _thursday = DateTime(2026, 3, 12);
final _friday = DateTime(2026, 3, 13);

List<PlannedShare> _plan(DateTime now, [AppSettings settings = _both]) =>
    planShares(now: now, settings: settings, content: devContent);

void main() {
  group('the record of the day', () {
    test('is the same for a day and never the same two days in a row', () {
      expect(_pool.length, greaterThan(30));
      var key = '2026-01-01';
      String? previous;
      for (var i = 0; i < 800; i++) {
        final today = dailyShare(_pool, key)!.id;
        expect(dailyShare(_pool, key)!.id, today);
        expect(today, isNot(previous));
        previous = today;
        key = addDays(key, 1);
      }
    });

    test('does not come back before every record had its day', () {
      final seen = <String>{
        for (var i = 0; i < _pool.length; i++)
          dailyShare(_pool, addDays('2026-01-01', i))!.id,
      };
      expect(seen.length, _pool.length);
    });

    test('another one goes through every record too', () {
      final seen = <String>{
        for (var step = 0; step < _pool.length; step++)
          dailyShare(_pool, '2026-03-10', step: step)!.id,
      };
      expect(seen.length, _pool.length);
    });

    test('has a grade or is from the Quran, and is never a weekly one', () {
      for (final d in _pool) {
        expect(d.isQuran || d.grade != null, isTrue, reason: d.id);
        expect(weeklyShareIds, isNot(contains(d.id)));
      }
    });

    test('small or empty content still works or gives nothing', () {
      final one = ContentLibrary(version: 't', adhkar: [_pool.first]);
      expect(
        dailyShare(dailySharePool(one), '2026-03-10', step: 3),
        _pool.first,
      );
      expect(dailyShare(dailySharePool(_none), '2026-03-10'), isNull);
      expect(weeklyShare(_none, ShareSlot.friday, _friday), isNull);
      expect(weeklyShare(one, ShareSlot.friday, _friday), _pool.first);
      expect(
        planShares(now: _thursday, settings: _both, content: _none),
        isEmpty,
      );
    });
  });

  group('what may be posted', () {
    PostingProblem? of(String id) => postingProblem(devContent.byId(id)!);

    test('is checked, sourced, short and understood alone', () {
      Dhikr record({
        String text = 'نص قصير',
        String? source = 'مصدر',
        bool reviewed = true,
      }) => Dhikr(
        id: 'x',
        kinds: const {},
        order: 0,
        text: text,
        repeat: 1,
        reviewed: reviewed,
        source: source,
      );
      expect(postingProblem(record()), isNull);
      expect(
        postingProblem(record(reviewed: false)),
        PostingProblem.unreviewed,
      );
      expect(postingProblem(record(source: ' ')), PostingProblem.noSource);
      expect(
        postingProblem(record(text: 'ا' * (maxPictureLetters + 1))),
        PostingProblem.tooLong,
      );
      expect(postingProblem(record(text: 'أ -ب- ج')), PostingProblem.aside);
      expect(
        postingProblem(record(text: 'قلها مِائَةَ مَرَّةٍ')),
        PostingProblem.count,
      );
    });

    test('leaves out of the hand-picked lists only these', () {
      final left = {
        for (final id in [...dailyShareIds, ...weeklyShareIds])
          if (devContent.byId(id) != null && of(id) != null) id: of(id),
      };
      expect(left, {
        'morning-evening-004': PostingProblem.unreviewed,
        'hadith-65923': PostingProblem.unreviewed,
        'hadith-5502': PostingProblem.unreviewed,
        'hadith-65910': PostingProblem.unreviewed,
        'hadith-65755': PostingProblem.aside,
        'hadith-5433': PostingProblem.needsExplanation,
        'hadith-3350': PostingProblem.needsExplanation,
      });
    });

    test('nothing else is ever offered', () {
      for (final d in dailySharePool(devContent)) {
        expect(postingProblem(d), isNull, reason: d.id);
      }
      for (var week = 0; week < weeklyShareIds.length; week++) {
        for (final slot in ShareSlot.values) {
          final d = weeklyShare(
            devContent,
            slot,
            _friday.add(Duration(days: 7 * week)),
          )!;
          expect(postingProblem(d), isNull, reason: d.id);
        }
      }
    });
  });

  group('the weekly records', () {
    test('every id is in the content', () {
      // The source of the content, which also has what is withheld from builds.
      final source = jsonDecode(
        File('content/adhkar.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final ids = {for (final r in source['adhkar'] as List) (r as Map)['id']};
      expect(ids, containsAll(weeklyShareIds));
      expect(weeklyShareIds.toSet().length, weeklyShareIds.length);
    });

    test('differ between the two days and repeat as late as possible', () {
      final ids = <String>[
        for (var week = 0; week < 30; week++)
          for (final slot in ShareSlot.values)
            weeklyShare(
              devContent,
              slot,
              DateTime(2026, 3, 12 + week * 7 + slot.index),
            )!.id,
      ];
      final length = [
        for (final id in weeklyShareIds)
          if (devContent.byId(id) case final d? when postingProblem(d) == null)
            d,
      ].length;
      expect(length, greaterThanOrEqualTo(10));
      for (var i = 0; i + length <= ids.length; i++) {
        expect(ids.sublist(i, i + length).toSet().length, length);
      }
    });

    test('the slot runs from Thursday afternoon to the sunset of Friday', () {
      const s = AppSettings();
      ShareSlot? at(int day, int hour, [int minute = 0, AppSettings? with_]) =>
          shareSlotAt(DateTime(2026, 3, day, hour, minute), with_ ?? s);
      expect(at(11, 20), isNull);
      expect(at(12, 16, 59), isNull);
      expect(at(12, 17), ShareSlot.thursday);
      expect(at(13, 0), ShareSlot.friday);
      expect(at(13, 17, 59), ShareSlot.friday);
      expect(at(13, 18), isNull);
      expect(at(14, 9), isNull);

      final city = AppSettings(prayer: cairo);
      final sunset = cairo.timesOn(_friday)[PrayerTime.maghrib]!;
      expect(
        shareSlotAt(sunset.subtract(const Duration(minutes: 2)), city),
        ShareSlot.friday,
      );
      expect(shareSlotAt(sunset.add(const Duration(minutes: 1)), city), isNull);
    });
  });

  group('weekly notifications', () {
    test('Thursday at 17:00 and Friday at 09:00, some weeks ahead', () {
      final plan = _plan(DateTime(2026, 3, 10, 8));
      expect(plan.length, 2 * shareWeeks);
      for (final share in plan) {
        expect(share.at.weekday, share.slot!.weekday);
        expect((
          share.at.hour,
          share.at.minute,
        ), share.slot == ShareSlot.thursday ? (17, 0) : (9, 0));
        expect(share.dhikr, weeklyShare(devContent, share.slot!, share.at));
        expect(isShareId(share.id), isTrue);
      }
      expect({for (final s in plan) s.id}.length, plan.length);
    });

    test('every other day has the picture of the home screen at 20:00', () {
      final plan = _plan(
        DateTime(2026, 3, 10, 8),
        _both.copyWith(pictures: const SharePictures().withAll(on: true)),
      );
      expect(plan.length, shareWeeks * 7);
      expect({for (final s in plan) s.id}.length, plan.length);
      final pool = dailySharePool(devContent);
      for (final share in plan) {
        expect(isShareId(share.id), isTrue);
        final weekly = ShareSlot.on(share.at);
        expect(share.slot, weekly);
        if (weekly != null) continue;
        expect((share.at.hour, share.at.minute), (20, 0));
        expect(share.dhikr, dailyShare(pool, dayKey(share.at)));
      }
      // One picture a day, and the day has its own when the weekly is off.
      const fridayOff = SharePictures(daily: true, thursday: true);
      expect(fridayOff.announcedOn(DateTime(2026, 3, 13)), (slot: null));
      expect(fridayOff.announcedOn(DateTime(2026, 3, 12)), (
        slot: ShareSlot.thursday,
      ));
    });

    test('ids stay the same from one day to the next and clash with none', () {
      final first = {for (final s in _plan(DateTime(2026, 3, 10))) s.at: s.id};
      for (final s in _plan(DateTime(2026, 3, 13, 12))) {
        if (first[s.at] case final id?) expect(s.id, id);
      }
      final others = {
        for (final kind in [0, 1, 2]) ...[
          for (var i = 0; i < reminderDays; i++) (kind + 1) * 100 + i,
          900 + kind,
        ],
        990,
      };
      for (final s in _plan(DateTime(2026, 3, 10))) {
        expect(others, isNot(contains(s.id)));
        expect(isNudgeId(s.id) || isPrayerId(s.id), isFalse);
      }
    });

    test('a changed time, one switched off and muted', () {
      final changed = _both.copyWith(
        pictures: const SharePictures(friday: true, fridayMinute: 7 * 60 + 30),
      );
      final plan = _plan(DateTime(2026, 3, 10), changed);
      expect({for (final s in plan) s.slot}, {ShareSlot.friday});
      expect((plan.first.at.hour, plan.first.at.minute), (7, 30));
      expect(_plan(_thursday, _both.copyWith(muted: true)), isEmpty);
      expect(_plan(_thursday, const AppSettings()), isEmpty);
    });

    // Daylight saving in Egypt begins on a Friday and ends on a Thursday. Run
    // with TZ=Africa/Cairo to cross them.
    test('keep the wall-clock time across the clock changes', () {
      for (final start in [DateTime(2026, 4, 17), DateTime(2026, 10, 19)]) {
        for (final share in _plan(start)) {
          expect(share.at.hour, share.slot == ShareSlot.thursday ? 17 : 9);
        }
      }
    });

    test('follow a wird reminder that would arrive with them', () {
      final s = _both.copyWith(
        reminders: <WirdKind, ReminderSetting>{}
          ..addAll(AppSettings.defaultReminders)
          ..[WirdKind.evening] = const ReminderSetting(
            minute: 17 * 60,
            enabled: true,
          ),
      );
      final at = shareTimeOn(s, devContent, ShareSlot.thursday, _thursday);
      expect((at.hour, at.minute), (17, 10));
    });

    test('never come with a wird reminder that a prayer has moved', () {
      final s = _both.copyWith(
        prayer: cairo,
        prayerAlerts: const PrayerAlerts(enabled: true),
        reminders: {
          ...AppSettings.defaultReminders,
          WirdKind.evening: const ReminderSetting(
            minute: 17 * 60,
            enabled: true,
          ),
        },
      );
      for (var week = 0; week < 52; week++) {
        final date = DateTime(2026, 1, 1 + 7 * week);
        final picture = shareTimeOn(s, devContent, ShareSlot.thursday, date);
        final others = [
          wirdReminderAt(s, WirdKind.evening, date),
          ...prayerAlertTimes(s, date),
        ];
        for (final other in others) {
          expect(
            picture.difference(other).abs(),
            greaterThanOrEqualTo(shareSpacing),
            reason: '$date',
          );
        }
      }
    });

    test('a due one is not cancelled while it may still arrive', () {
      final due = _plan(DateTime(2026, 3, 12, 8)).first;
      final now = DateTime(2026, 3, 12, 17, 30);
      final all = planAll(
        now: now,
        settings: _both,
        content: devContent,
        facts: const ReminderFacts(),
      );
      expect(lateIds(all, now).where(isShareId), {due.id});
    });

    test('dhikr notifications keep away', () {
      final s = _both.copyWith(
        nudges: const NudgeSettings(
          enabled: true,
          perDay: 5,
          from: 8 * 60,
          to: 18 * 60,
        ),
      );
      final shares = _plan(DateTime(2026, 3, 12), s);
      for (final n in planNudges(
        now: DateTime(2026, 3, 12),
        settings: s,
        content: devContent,
        seed: 1,
      )) {
        for (final share in shares) {
          expect(
            n.at.difference(share.at).abs(),
            greaterThanOrEqualTo(nudgeSpacing),
          );
        }
      }
    });

    test('the payload leads to the record it names', () {
      final target = NotificationTarget.parse(
        NotificationTarget.sharePayload('hadith-65928'),
      );
      expect((target! as SharePictureTarget).id, 'hadith-65928');
    });
  });

  group('settings', () {
    AppSettings read(Map<String, dynamic> json) => AppSettings.fromJson(
      jsonDecode(jsonEncode(json)) as Map<String, dynamic>,
    );

    test('old settings with reminders on get the pictures', () {
      for (final old in [
        const AppSettings(nudges: NudgeSettings(enabled: true)),
        const AppSettings(prayerAlerts: PrayerAlerts(enabled: true)),
        const AppSettings().copyWith(
          reminders: <WirdKind, ReminderSetting>{}
            ..addAll(AppSettings.defaultReminders)
            ..[WirdKind.sleep] = const ReminderSetting(
              minute: 60,
              enabled: true,
            ),
        ),
      ]) {
        final migrated = read(old.toJson()..remove('pictures')).pictures;
        expect(
          (migrated.daily, migrated.thursday, migrated.friday),
          (true, true, true),
        );
      }
      final quiet = read(const AppSettings().toJson()..remove('pictures'));
      expect(quiet.pictures.any, isFalse);
    });

    test('the choice survives a round trip and damage falls back', () {
      const chosen = AppSettings(
        nudges: NudgeSettings(enabled: true),
        pictures: SharePictures(friday: true, fridayMinute: 500),
      );
      final again = read(chosen.toJson()).pictures;
      expect(
        (again.thursday, again.friday, again.fridayMinute),
        (false, true, 500),
      );
      // From before the daily picture: it follows the weekly choice.
      final older = SharePictures.fromJson(
        const SharePictures(friday: true).toJson()..remove('daily'),
      );
      expect(older.daily, isTrue);
      expect(
        SharePictures.fromJson(const SharePictures().toJson()..remove('daily'))
            .any,
        isFalse,
      );
      final damaged = SharePictures.fromJson({
        'thursday': 'yes',
        'thursdayMinute': 9999,
      });
      expect((damaged.thursday, damaged.thursdayMinute), (false, 17 * 60));
    });
  });

  test('the picked records are there, sourced, and mostly remembrance', () {
    final pool = dailySharePool(devContent);
    // Those that wait for the reviewer are left out until approved.
    expect(pool.map((d) => d.id).toSet(), {
      for (final id in dailyShareIds)
        if (devContent.byId(id)!.reviewed) id,
    });
    for (final d in pool) {
      expect(d.isQuran || (d.source != null && d.grade != null), isTrue);
    }
    final kinds = <SuggestionType, int>{};
    for (final d in pool) {
      kinds.update(suggestionTypeOf(d), (n) => n + 1, ifAbsent: () => 1);
    }
    final remembrance = kinds.remove(SuggestionType.dhikr)!;
    expect(kinds.values.every((n) => n < remembrance), isTrue);
  });
}
