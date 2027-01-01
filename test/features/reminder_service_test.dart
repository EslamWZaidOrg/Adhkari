import 'dart:convert';

import 'package:adhkari/core/inbox.dart';
import 'package:adhkari/features/inbox/inbox_store.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/message_planner.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/reminder_kinds.dart';
import 'package:adhkari/features/reminders/nudge_planner.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/reminder_planner.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/features/reminders/share_planner.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;

import '../support/app.dart';

/// What the service asks of the notification plugin. The phone itself is not
/// tested.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final calls = <MethodCall>[];
  final pending = <int>{};
  var exactAllowed = false;
  var allowed = false;
  late AppDatabase db;

  setUp(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    calls.clear();
    pending.clear();
    exactAllowed = false;
    allowed = false;
    db = memoryDatabase();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          final arguments = call.arguments;
          switch (call.method) {
            case 'zonedSchedule':
              pending.add((arguments as Map)['id'] as int);
            case 'cancel':
              pending.remove((arguments as Map)['id'] as int);
            case 'pendingNotificationRequests':
              return [
                for (final id in pending) {'id': id},
              ];
            case 'initialize':
              return true;
            case 'getActiveNotifications':
              return <Object>[];
            case 'areNotificationsEnabled':
              return allowed;
            case 'canScheduleExactNotifications':
              return exactAllowed;
          }
          return null;
        });
  });
  tearDown(() => db.close());

  List<Map<Object?, Object?>> scheduled() => [
    for (final call in calls)
      if (call.method == 'zonedSchedule') call.arguments as Map,
  ];

  // The plugin refuses times that have passed by the clock of the machine.
  final today = DateTime.now();
  final tomorrow = DateTime(today.year, today.month, today.day + 1, 0, 1);

  Future<void> sync(ReminderService service, AppSettings settings) => service
      .sync(db: db, settings: settings, content: devContent, now: tomorrow);

  test('the reminder of Friday says the maghrib and leads home', () async {
    await sync(
      ReminderService(),
      AppSettings(
        prayer: cairo,
        message: const AppMessage(enabled: false),
        seasons: const SeasonSettings(friday: true),
      ),
    );
    final l10n = lookupAppLocalizations(const Locale('ar'));
    final fridays = [
      for (final n in scheduled())
        if (n['payload'] == 'season') n,
    ];
    // Two weeks ahead.
    expect(fridays.length, 2);
    expect(fridays.first['title'], l10n.seasonFridayTitle);
    expect(NotificationTarget.parse('season'), isA<HomeTarget>());
  });

  test('keeps for the page of notifications what it plans to ring', () async {
    const on = AppSettings(
      message: AppMessage(enabled: false),
      nudges: NudgeSettings(enabled: true, perDay: 2, friday: true),
    );
    final service = ReminderService();
    await sync(service, on);
    // Without the permission nothing will be shown.
    expect(parseInboxPlan(await db.readValue(inboxPlanKey)), isEmpty);
    allowed = true;
    await sync(service, on);
    final plan = parseInboxPlan(await db.readValue(inboxPlanKey));
    expect(plan, hasLength(2 * nudgeDays + 1));
    expect(plan.every((e) => e.kind == InboxKind.dhikr), isTrue);
    await sync(service, on.copyWith(muted: true));
    expect(parseInboxPlan(await db.readValue(inboxPlanKey)), isEmpty);
  });

  test('schedules whole texts, then cancels them when muted', () async {
    // The note of the app has a test of its own.
    const on = AppSettings(
      message: AppMessage(enabled: false),
      nudges: NudgeSettings(enabled: true, perDay: 2, friday: true),
    );
    final service = ReminderService();
    await sync(service, on);
    final all = scheduled();
    expect(all.length, 2 * nudgeDays + 1);
    expect(all.every((a) => isNudgeId(a['id']! as int)), isTrue);
    for (final arguments in all) {
      final android = arguments['platformSpecifics']! as Map;
      expect(android['channelId'], 'dhikr_dua_v2');
      expect(android['scheduleMode'], 'inexactAllowWhileIdle');
      final target = NotificationTarget.parse(arguments['payload'] as String?);
      if (target case DhikrTarget(:final id)) {
        expect(arguments['body'], contains(devContent.byId(id)!.text));
        expect(
          jsonEncode(android['styleInformation']),
          contains(jsonEncode(devContent.byId(id)!.text).replaceAll('"', '')),
        );
      } else {
        expect(target, isA<ChapterTarget>());
      }
    }

    // A second sync changes nothing.
    calls.clear();
    await sync(service, on);
    expect(scheduled(), isEmpty);
    expect(
      calls.where(
        (c) =>
            c.method == 'cancel' &&
            isNudgeId((c.arguments as Map)['id'] as int),
      ),
      isEmpty,
    );

    await sync(service, on.copyWith(muted: true));
    expect(pending, isEmpty);
  });

  test('a time that passes while planning does not stop the others', () async {
    final on = AppSettings(
      message: const AppMessage(enabled: false),
      reminders: {
        ...AppSettings.defaultReminders,
        WirdKind.evening: const ReminderSetting(minute: 17 * 60, enabled: true),
      },
      pictures: const SharePictures(thursday: true, friday: true),
    );
    await ReminderService().sync(
      db: db,
      settings: on,
      content: devContent,
      now: DateTime(today.year, today.month, today.day - 8),
    );
    final ids = {for (final a in scheduled()) a['id']! as int};
    expect(ids.where((id) => !isShareId(id)).length, reminderDays);
    expect(ids.where(isShareId).length, 2 * shareWeeks);
  });

  test(
    'prayer notifications say the real time and lead to its screen',
    () async {
      final on = AppSettings(
        message: const AppMessage(enabled: false),
        prayer: cairo,
        prayerAlerts: const PrayerAlerts(enabled: true, early: false),
      );
      final l10n = lookupAppLocalizations(const Locale('ar'));
      final service = ReminderService();
      await sync(service, on);
      final all = scheduled();
      expect(all.length, 5 * prayerDays);
      final first = all.first;
      final android = first['platformSpecifics']! as Map;
      expect(android['channelId'], 'prayer_times_v2');
      expect(android['importance'], Importance.high.value);
      expect(android['scheduleMode'], 'inexactAllowWhileIdle');
      expect(
        android['timeoutAfter'],
        const Duration(minutes: 45).inMilliseconds,
      );
      expect(first['payload'], 'prayer');
      expect(first['title'], l10n.prayerNowTitle(l10n.prayerFajr));
      final time = cairo.timesOn(tomorrow)[PrayerTime.fajr]!;
      expect(
        first['body'],
        l10n.prayerAlertBody(l10n.timeOf(time, on), l10n.cityName(cairo.city)),
      );

      calls.clear();
      await sync(service, on);
      expect(scheduled(), isEmpty);

      final early = on.copyWith(
        prayerAlerts: on.prayerAlerts.copyWith(
          before: 10,
          early: true,
          atTime: false,
        ),
      );
      await sync(service, early);
      expect(scheduled().first['title'], l10n.prayerSoonTitle('الفجر'));
      expect(
        (scheduled().first['platformSpecifics']! as Map)['timeoutAfter'],
        const Duration(minutes: 25).inMilliseconds,
      );

      await sync(service, early.withoutCity());
      expect(pending.where(isPrayerId), isEmpty);
    },
  );

  test('everything is exact where Android allows it', () async {
    exactAllowed = true;
    await sync(
      ReminderService(),
      AppSettings(
        nudges: const NudgeSettings(enabled: true),
        prayer: cairo,
        prayerAlerts: const PrayerAlerts(enabled: true),
      ),
    );
    final all = scheduled();
    expect(all.where((call) => isPrayerId(call['id']! as int)), isNotEmpty);
    expect(
      {
        for (final call in all)
          (call['platformSpecifics']! as Map)['scheduleMode'],
      },
      {'exactAllowWhileIdle'},
    );
  });

  test(
    'a change of the exact alarm permission sets every alarm again',
    () async {
      final service = ReminderService();
      final on = AppSettings(
        nudges: const NudgeSettings(enabled: true),
        prayer: cairo,
        prayerAlerts: const PrayerAlerts(enabled: true),
      );
      Set<Object?> modes() => {
        for (final call in scheduled())
          (call['platformSpecifics']! as Map)['scheduleMode'],
      };
      await sync(service, on);
      final all = scheduled().length;
      expect(modes(), {'inexactAllowWhileIdle'});
      calls.clear();
      exactAllowed = true;
      await sync(service, on);
      expect(scheduled(), hasLength(all));
      expect(modes(), {'exactAllowWhileIdle'});
    },
  );

  test('no notification carries the review label', () async {
    final service = ReminderService();
    await sync(
      service,
      const AppSettings(nudges: NudgeSettings(enabled: true)),
    );
    const label = 'لم يُراجع';
    for (final arguments in scheduled()) {
      expect(arguments['body'], isNot(contains(label)));
    }
  });

  test(
    'weekly pictures name their record and are cancelled when off',
    () async {
      const on = AppSettings(
        message: AppMessage(enabled: false),
        pictures: SharePictures(thursday: true, friday: true),
      );
      final l10n = lookupAppLocalizations(const Locale('ar'));
      final service = ReminderService();
      await sync(service, on);
      final all = scheduled();
      expect(all.length, 2 * shareWeeks);
      for (final arguments in all) {
        expect(isShareId(arguments['id']! as int), isTrue);
        final android = arguments['platformSpecifics']! as Map;
        expect(android['channelId'], 'share_pictures_v2');
        final target =
            NotificationTarget.parse(arguments['payload'] as String?)!
                as SharePictureTarget;
        expect(arguments['body'], contains(devContent.byId(target.id)!.text));
        expect(
          arguments['title'],
          anyOf(
            l10n.dailyThursdayNotification,
            l10n.dailyFridayNotification,
            l10n.msgThursday,
            l10n.msgFriday,
          ),
        );
      }

      calls.clear();
      await sync(service, on);
      expect(scheduled(), isEmpty);

      await sync(
        service,
        on.copyWith(pictures: const SharePictures(friday: true)),
      );
      expect(pending.where(isShareId), hasLength(shareWeeks));
      await sync(service, on.copyWith(muted: true));
      expect(pending, isEmpty);
    },
  );

  test('the note of the app is scheduled, kept and taken away', () async {
    const on = AppSettings(message: AppMessage());
    final l10n = lookupAppLocalizations(const Locale('ar'));
    final service = ReminderService();
    await sync(service, on);
    final all = scheduled();
    expect(all.length, messageDays);
    for (final arguments in all) {
      expect(isMessageId(arguments['id']! as int), isTrue);
      final android = arguments['platformSpecifics']! as Map;
      expect(android['channelId'], 'app_message_v2');
      expect(android['largeIcon'], 'ic_message_large');
      final target = NotificationTarget.parse(arguments['payload'] as String?);
      switch (target) {
        case DhikrTarget(:final id):
          expect(arguments['body'], contains(devContent.byId(id)!.text));
          expect(arguments['title'], contains(' · '));
        case WirdTarget(:final kind):
          expect(arguments['body'], contains(l10n.wirdName(kind)));
        default:
          fail('$target');
      }
    }

    calls.clear();
    await sync(service, on);
    expect(scheduled(), isEmpty);

    await sync(service, on.copyWith(muted: true));
    expect(pending, isEmpty);
  });

  test('the words of a wird reminder change from day to day', () async {
    final on = AppSettings(
      message: const AppMessage(enabled: false),
      reminders: {
        ...AppSettings.defaultReminders,
        WirdKind.morning: const ReminderSetting(minute: 6 * 60, enabled: true),
      },
    );
    await sync(ReminderService(), on);
    final days = scheduled().take(3).toList();
    expect({for (final d in days) d['title']}.length, 3);
    expect({for (final d in days) d['body']}.length, 3);
  });

  test('one that cannot be set does not stop the others', () async {
    final on = withPreset(
      AppSettings(prayer: cairo),
      ReminderPreset.many,
      devContent,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          switch (call.method) {
            case 'pendingNotificationRequests':
              throw PlatformException(code: 'corrupt');
            case 'getActiveNotifications' || 'cancel':
              throw PlatformException(code: 'no');
            case 'zonedSchedule':
              final id = (call.arguments as Map)['id'] as int;
              // Every wird reminder fails.
              if (id < 400) throw PlatformException(code: 'no');
              pending.add(id);
            case 'canScheduleExactNotifications':
              return false;
          }
          return null;
        });
    await sync(ReminderService(), on);
    expect(pending.where(isPrayerId), isNotEmpty);
    expect(pending.where(isShareId), isNotEmpty);
    expect(pending.where(isNudgeId), isNotEmpty);
    expect(pending.where(isMessageId), isNotEmpty);
    expect(pending.where((id) => id >= 1700 && id < 1800), isNotEmpty);
  });

  test('the soonest ones are set first', () async {
    await sync(
      ReminderService(),
      withPreset(AppSettings(prayer: cairo), ReminderPreset.many, devContent),
    );
    final times = [
      for (final a in scheduled()) a['scheduledDateTime']! as String,
    ];
    expect(times, [...times]..sort());
    expect(times.length, lessThan(395));
  });

  test('an exact alarm that is refused is set the ordinary way', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          switch (call.method) {
            case 'canScheduleExactNotifications':
              return true;
            case 'pendingNotificationRequests':
              return <Object>[];
            case 'zonedSchedule':
              final android = (call.arguments as Map)['platformSpecifics'];
              if ((android as Map)['scheduleMode'] != 'inexactAllowWhileIdle') {
                throw PlatformException(code: 'exact_alarms_not_permitted');
              }
              pending.add((call.arguments as Map)['id'] as int);
          }
          return null;
        });
    await sync(
      ReminderService(),
      AppSettings(
        prayer: cairo,
        prayerAlerts: const PrayerAlerts(enabled: true),
      ),
    );
    expect(pending.length, 10 * prayerDays);
  });

  test('the test in a minute is a real alarm that a sync leaves', () async {
    final service = ReminderService();
    await service.scheduleTest(lookupAppLocalizations(const Locale('ar')));
    expect(scheduled().single['id'], 991);
    await sync(service, const AppSettings());
    expect(pending, {991});
  });

  test('a spoken prayer on Android is no notification and still a prayer '
      'of the inbox', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return switch (call.method) {
            'areNotificationsEnabled' => true,
            'pendingNotificationRequests' => <Object>[],
            'getActiveNotifications' => <Object>[],
            _ => null,
          };
        });
    final alerts = const PrayerAlerts(
      enabled: true,
      early: false,
      prayers: {PrayerTime.asr},
    ).withSound(PrayerTime.asr, PrayerSound.voice);
    await sync(
      ReminderService(),
      AppSettings(
        prayer: cairo,
        prayerAlerts: alerts,
        message: const AppMessage(enabled: false),
      ),
    );
    expect(scheduled().where((n) => n['payload'] == 'prayer'), isEmpty);
    final kept = parseInboxPlan(await db.readValue(inboxPlanKey));
    expect(kept.where((e) => e.kind == InboxKind.prayer), isNotEmpty);
  });
}
