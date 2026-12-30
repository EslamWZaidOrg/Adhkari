import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/nudge_planner.dart';
import 'package:adhkari/features/reminders/planned_alarms.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late AppDatabase db;
  late List<int> scheduled;

  /// What PlannedAlarms.kt keeps, by id.
  late Map<Object?, Object?> stored;

  setUp(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    db = AppDatabase(NativeDatabase.memory());
    scheduled = [];
    stored = {};
    messenger
      ..setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        (call) async {
          if (call.method == 'zonedSchedule') {
            scheduled.add((call.arguments as Map)['id'] as int);
          }
          return call.method == 'pendingNotificationRequests'
              ? <Map<Object?, Object?>>[]
              : null;
        },
      )
      ..setMockMethodCallHandler(const MethodChannel('adhkari/alarms'), (
        call,
      ) async {
        if (call.method == 'save') stored = {...call.arguments as Map};
        return call.method == 'load' ? stored : null;
      });
  });
  tearDown(() => db.close());

  final today = DateTime.now();
  final tomorrow = DateTime(today.year, today.month, today.day + 1, 0, 1);
  const on = AppSettings(
    message: AppMessage(enabled: false),
    nudges: NudgeSettings(enabled: true, perDay: 2),
  );

  /// Each call is a new start of the app.
  Future<void> start(AppSettings settings) => ReminderService().sync(
    db: db,
    settings: settings,
    content: devContent,
    now: tomorrow,
  );

  test('a second start schedules nothing again', () async {
    await start(on);
    expect(scheduled, hasLength(2 * nudgeDays));
    expect(stored, hasLength(2 * nudgeDays));
    scheduled.clear();
    await start(on);
    expect(scheduled, isEmpty);
  });

  test('only the alarms that Android lost are set again', () async {
    await start(on);
    final lost = scheduled.take(3).toList();
    scheduled.clear();
    // PlannedAlarms.kt leaves these out after they are gone.
    for (final id in lost) {
      stored.remove('$id');
    }
    await start(on);
    expect(scheduled.toSet(), lost.toSet());
  });

  test('without the other side everything is scheduled', () async {
    messenger.setMockMethodCallHandler(
      const MethodChannel('adhkari/alarms'),
      null,
    );
    await start(on);
    await start(on);
    expect(scheduled, hasLength(4 * nudgeDays));
  });

  test('nothing is remembered of what is switched off', () async {
    await start(on);
    await start(on.copyWith(muted: true));
    expect(stored, isEmpty);
  });

  test('the mark is the same at every start and differs by text', () {
    expect(markOf(''), '811c9dc5');
    expect(markOf('a'), 'e40c292c');
    expect(markOf('ab'), isNot(markOf('ba')));
  });
}
