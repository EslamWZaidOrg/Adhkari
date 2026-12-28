import 'dart:convert';

import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/nudge_planner.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

/// What the service asks of the notification plugin. The phone itself is not
/// tested.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final calls = <MethodCall>[];
  final pending = <int>{};
  late AppDatabase db;

  setUp(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    calls.clear();
    pending.clear();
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
            case 'canScheduleExactNotifications':
              return false;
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

  test('schedules whole texts, then cancels them when muted', () async {
    const on = AppSettings(nudges: NudgeSettings(enabled: true, friday: true));
    final service = ReminderService();
    await sync(service, on);
    final all = scheduled();
    expect(all.length, 2 * nudgeDays + 1);
    expect(all.every((a) => isNudgeId(a['id']! as int)), isTrue);
    for (final arguments in all) {
      final android = arguments['platformSpecifics']! as Map;
      expect(android['channelId'], 'dhikr_dua');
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
}
