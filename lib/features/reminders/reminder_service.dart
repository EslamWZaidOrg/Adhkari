import 'package:adhkari/app/labels.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_planner.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

const _snoozeAction = 'snooze';
const _startAction = 'start';
const _testId = 990;
const _snoozeTime = Duration(minutes: 30);

final reminderServiceProvider = Provider<ReminderService>(
  (ref) => ReminderService(),
);

/// Runs in its own isolate when "remind me later" is tapped.
@pragma('vm:entry-point')
Future<void> onReminderAction(NotificationResponse response) async {
  final kind = WirdKind.fromCategory(response.payload);
  if (response.actionId != _snoozeAction || kind == null) return;
  WidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase();
  final AppSettings settings;
  try {
    settings = await AppSettings.load(db);
  } finally {
    await db.close();
  }
  final service = ReminderService();
  await service.initialize(onOpen: (_) {});
  await service.snooze(
    kind,
    DateTime.now(),
    lookupAppLocalizations(settings.language.locale),
  );
}

class ReminderService {
  final _plugin = FlutterLocalNotificationsPlugin();

  /// What this process has scheduled. Starts empty on purpose: a force stop
  /// deletes the alarms but not the plugin's own list of them, so the first
  /// sync after a start always schedules everything again.
  final _scheduled = <int, DateTime>{};

  /// The language of the scheduled texts.
  AppLanguage? _language;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation();

  Future<void> initialize({required void Function(WirdKind) onOpen}) =>
      _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
        ),
        onDidReceiveNotificationResponse: (response) {
          final kind = WirdKind.fromCategory(response.payload);
          if (kind != null) onOpen(kind);
        },
        onDidReceiveBackgroundNotificationResponse: onReminderAction,
      );

  /// The wird of the notification that started the app, if any.
  Future<WirdKind?> launchKind() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (!(details?.didNotificationLaunchApp ?? false)) return null;
    return WirdKind.fromCategory(details!.notificationResponse?.payload);
  }

  Future<bool> isAllowed() async =>
      await _android?.areNotificationsEnabled() ?? false;

  Future<bool> requestPermission() async =>
      await _android?.requestNotificationsPermission() ?? false;

  Future<void> openSettings() async => _plugin.openAppNotificationSettings();

  Future<void> sendTest(AppLocalizations l10n) => _plugin.show(
    id: _testId,
    title: l10n.testTitle,
    body: l10n.testBody,
    notificationDetails: _details(l10n, withSnooze: false, withStart: false),
  );

  /// Replaces all planned reminders with an up-to-date plan.
  Future<void> sync({
    required AppDatabase db,
    required AppSettings settings,
    required ContentLibrary content,
    required DateTime now,
  }) async {
    final l10n = lookupAppLocalizations(settings.language.locale);
    if (_language != settings.language) _scheduled.clear();
    _language = settings.language;
    final completed = await db.completedOn(settings.dayKeyAt(now));
    final plan = {
      for (final r in planReminders(
        now: now,
        settings: settings,
        completedToday: completed,
        content: content,
      ))
        r.id: r,
    };
    final pending = {
      for (final p in await _plugin.pendingNotificationRequests()) p.id,
    };
    for (final kind in WirdKind.timed) {
      for (final id in reminderIds(kind)) {
        if (!plan.containsKey(id) && pending.contains(id)) {
          _scheduled.remove(id);
          await _plugin.cancel(id: id);
        }
      }
      if (completed.contains(kind) || !settings.reminders[kind]!.enabled) {
        await _plugin.cancel(id: snoozeId(kind));
      }
      if (completed.contains(kind)) await _dismissShown(kind);
    }
    for (final reminder in plan.values) {
      final at = reminder.at.toUtc();
      if (_scheduled[reminder.id] == at) continue;
      await _schedule(reminder.id, reminder.kind, at, l10n, withSnooze: true);
      _scheduled[reminder.id] = at;
    }
  }

  /// Removes a reminder that is still in the notification shade.
  Future<void> _dismissShown(WirdKind kind) async {
    final shown = await _android?.getActiveNotifications() ?? const [];
    for (final n in shown) {
      final id = n.id;
      if (id != null && reminderIds(kind).contains(id)) {
        await _plugin.cancel(id: id);
      }
    }
  }

  /// A snoozed reminder has no snooze button, so a wird never gets more than
  /// two reminders a day.
  Future<void> snooze(WirdKind kind, DateTime now, AppLocalizations l10n) =>
      _schedule(
        snoozeId(kind),
        kind,
        now.add(_snoozeTime),
        l10n,
        withSnooze: false,
      );

  /// Android 12 and newer deliver an inexact alarm within an hour. Older
  /// versions may delay it by many hours, but let every app use exact alarms
  /// without a permission. This app never declares that permission, so newer
  /// versions always answer false here.
  Future<AndroidScheduleMode> _scheduleMode() async =>
      await _android?.canScheduleExactNotifications() ?? false
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  Future<void> _schedule(
    int id,
    WirdKind kind,
    DateTime at,
    AppLocalizations l10n, {
    required bool withSnooze,
  }) async => _plugin.zonedSchedule(
    id: id,
    title: l10n.reminderTitle(l10n.wirdName(kind)),
    body: l10n.reminderBody,
    payload: kind.category,
    // An absolute moment. A change of time zone triggers a new plan.
    scheduledDate: tz.TZDateTime.from(at, tz.UTC),
    notificationDetails: _details(l10n, withSnooze: withSnooze),
    androidScheduleMode: await _scheduleMode(),
  );

  NotificationDetails _details(
    AppLocalizations l10n, {
    required bool withSnooze,
    bool withStart = true,
  }) => NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      l10n.reminderChannel,
      category: AndroidNotificationCategory.reminder,
      actions: [
        if (withStart)
          AndroidNotificationAction(
            _startAction,
            l10n.start,
            showsUserInterface: true,
          ),
        if (withSnooze) AndroidNotificationAction(_snoozeAction, l10n.snooze),
      ],
    ),
  );
}
