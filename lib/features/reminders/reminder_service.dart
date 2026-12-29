import 'package:adhkari/app/labels.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/share_text.dart';
import 'package:adhkari/features/reminders/message_planner.dart';
import 'package:adhkari/features/reminders/notification_labels.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/nudge_planner.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/reminder_planner.dart';
import 'package:adhkari/features/reminders/share_planner.dart';
import 'package:adhkari/features/suggestions/rotation.dart';
import 'package:adhkari/features/suggestions/suggestion_controller.dart';
import 'package:adhkari/features/suggestions/suggestion_labels.dart';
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
  if (settings.muted) return;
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

  /// The same for the dhikr notifications, with what their words depend on.
  final _nudges = <int, (DateTime, String?, bool)>{};

  /// The same for the prayer notifications.
  final _prayers = <int, (DateTime, DateTime, String, bool)>{};

  /// The same for the weekly pictures.
  final _shares = <int, (DateTime, String, bool)>{};

  /// The same for the note of the app.
  final _messages = <int, (DateTime, String?, WirdKind?, bool)>{};

  /// The language of the scheduled texts.
  AppLanguage? _language;

  /// How the scheduled alarms were set.
  AndroidScheduleMode? _mode;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation();

  Future<void> initialize({
    required void Function(NotificationTarget) onOpen,
  }) => _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_notification'),
    ),
    onDidReceiveNotificationResponse: (response) {
      final target = _targetOf(response);
      if (target != null) onOpen(target);
    },
    onDidReceiveBackgroundNotificationResponse: onReminderAction,
  );

  static NotificationTarget? _targetOf(NotificationResponse? response) =>
      NotificationTarget.parse(response?.payload, actionId: response?.actionId);

  /// Where the notification that started the app leads, if any.
  Future<NotificationTarget?> launchTarget() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (!(details?.didNotificationLaunchApp ?? false)) return null;
    return _targetOf(details!.notificationResponse);
  }

  Future<bool> isAllowed() async =>
      await _android?.areNotificationsEnabled() ?? false;

  Future<bool> requestPermission() async =>
      await _android?.requestNotificationsPermission() ?? false;

  /// Whether alarms may be exact. Always so on Android 11 and older. Android 12
  /// and newer need a permission that the user gives in the system settings.
  Future<bool> isExactAllowed() async =>
      await _android?.canScheduleExactNotifications() ?? false;

  /// Opens the page of that permission and waits for the user to come back.
  Future<bool> requestExact() async =>
      await _android?.requestExactAlarmsPermission() ?? false;

  /// Without the permission Android 12 and newer deliver within an hour. Older
  /// versions could hold an inexact alarm for many hours.
  Future<AndroidScheduleMode> _scheduleMode() async => await isExactAllowed()
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  Future<void> openSettings() async => _plugin.openAppNotificationSettings();

  Future<void> sendTest(AppLocalizations l10n) => _plugin.show(
    id: _testId,
    title: l10n.testTitle,
    body: l10n.testBody,
    // Leads home, so that no welcome card covers the result of the test.
    payload: 'test',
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
    final mode = await _scheduleMode();
    if (_language != settings.language || _mode != mode) {
      _scheduled.clear();
      _nudges.clear();
      _prayers.clear();
      _shares.clear();
      _messages.clear();
    }
    _language = settings.language;
    _mode = mode;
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
      if (settings.muted ||
          completed.contains(kind) ||
          !settings.reminders[kind]!.enabled) {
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
    // Few, and one a week each.
    await _syncShares(settings, content, now, l10n, pending);
    // Before the dhikr, which can wait if the time runs out in the background.
    await _syncPrayers(settings, now, l10n, pending);
    await _syncNudges(db, settings, content, now, l10n, pending);
    await _syncMessages(db, settings, content, now, l10n, pending, completed);
  }

  Future<void> _syncMessages(
    AppDatabase db,
    AppSettings settings,
    ContentLibrary content,
    DateTime now,
    AppLocalizations l10n,
    Set<int> pending,
    Set<WirdKind> completed,
  ) async {
    final seed = Rotation.parse(await db.readValue(rotationKey))?.seed ?? 0;
    final plan = {
      for (final m in planMessages(
        now: now,
        settings: settings,
        content: content,
        completedToday: completed,
        seed: seed,
      ))
        m.id: m,
    };
    // Nothing of today is on its way after "stop all" or with the note off.
    final late = lateMessageIds(
      now: now,
      settings: settings,
      content: content,
      seed: seed,
    );
    for (final id in pending) {
      if (isMessageId(id) && !plan.containsKey(id) && !late.contains(id)) {
        _messages.remove(id);
        await _plugin.cancel(id: id);
      }
    }
    for (final message in plan.values) {
      final at = message.at.toUtc();
      final planned = (
        at,
        message.dhikr?.id,
        message.wird,
        settings.usesEasternDigits,
      );
      if (_messages[message.id] == planned) continue;
      await _scheduleMessage(message, at, settings, l10n);
      _messages[message.id] = planned;
    }
  }

  /// A whole dhikr, or a friendly word that leads to the waiting wird.
  Future<void> _scheduleMessage(
    PlannedMessage message,
    DateTime at,
    AppSettings settings,
    AppLocalizations l10n,
  ) async {
    final day = _dayNumber(message.at);
    final dhikr = message.dhikr;
    final heading = l10n.messageTitle(day);
    final body = dhikr == null
        ? l10n.messageAbout(l10n.wirdName(message.wird!), day)
        : _wordsOf(dhikr, settings, l10n);
    await _plugin.zonedSchedule(
      id: message.id,
      title: dhikr == null ? heading : '$heading · ${l10n.kindName(dhikr)}',
      body: body,
      payload: dhikr == null
          ? message.wird!.category
          : NotificationTarget.dhikrPayload(dhikr.id),
      scheduledDate: _momentOf(at),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'app_message',
          l10n.msgSwitch,
          category: AndroidNotificationCategory.reminder,
          visibility: NotificationVisibility.private,
          largeIcon: const DrawableResourceAndroidBitmap('ic_message_large'),
          styleInformation: BigTextStyleInformation(body),
          actions: [
            if (dhikr != null)
              AndroidNotificationAction(
                shareActionId,
                l10n.share,
                showsUserInterface: true,
              ),
          ],
        ),
      ),
      androidScheduleMode: await _scheduleMode(),
    );
  }

  Future<void> _syncShares(
    AppSettings settings,
    ContentLibrary content,
    DateTime now,
    AppLocalizations l10n,
    Set<int> pending,
  ) async {
    final plan = {
      for (final s in planShares(
        now: now,
        settings: settings,
        content: content,
      ))
        s.id: s,
    };
    final late = lateShareIds(now: now, settings: settings, content: content);
    for (final id in pending) {
      if (isShareId(id) && !plan.containsKey(id) && !late.contains(id)) {
        _shares.remove(id);
        await _plugin.cancel(id: id);
      }
    }
    for (final share in plan.values) {
      final at = share.at.toUtc();
      final planned = (at, share.dhikr.id, settings.usesEasternDigits);
      if (_shares[share.id] == planned) continue;
      await _scheduleShare(share, at, settings, l10n);
      _shares[share.id] = planned;
    }
  }

  /// Says that the picture is ready and how its text begins. A tap opens the
  /// share sheet of that record.
  Future<void> _scheduleShare(
    PlannedShare share,
    DateTime at,
    AppSettings settings,
    AppLocalizations l10n,
  ) async {
    final full = _wordsOf(share.dhikr, settings, l10n);
    await _plugin.zonedSchedule(
      id: share.id,
      title: switch (share.slot) {
        final ShareSlot slot => l10n.weeklyTitle(slot, _dayNumber(share.at)),
        null => l10n.shareCall(share.dhikr, _dayNumber(share.at)),
      },
      body: full,
      payload: NotificationTarget.sharePayload(share.dhikr.id),
      scheduledDate: _momentOf(at),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'share_pictures',
          l10n.dailyPictures,
          category: AndroidNotificationCategory.reminder,
          styleInformation: BigTextStyleInformation(full),
        ),
      ),
      androidScheduleMode: await _scheduleMode(),
    );
  }

  /// The whole text of a dhikr with its verses or who recorded it.
  String _wordsOf(Dhikr dhikr, AppSettings settings, AppLocalizations l10n) {
    final note = dhikr.isQuran
        ? [
            for (final r in dhikr.quranRefs)
              l10n.verseReference(r, settings.number),
          ].join('\n')
        : attributionOf(
            dhikr,
            source: settings.language == AppLanguage.english
                ? dhikr.english?.source ?? dhikr.source
                : dhikr.source,
          );
    return [
      ?dhikr.textBefore,
      dhikr.text,
      if (note.isNotEmpty) note,
    ].join('\n');
  }

  Future<void> _syncPrayers(
    AppSettings settings,
    DateTime now,
    AppLocalizations l10n,
    Set<int> pending,
  ) async {
    final plan = {
      for (final p in planPrayers(now: now, settings: settings)) p.id: p,
    };
    final late = latePrayerIds(now: now, settings: settings);
    for (final id in pending) {
      if (isPrayerId(id) && !plan.containsKey(id) && !late.contains(id)) {
        _prayers.remove(id);
        await _plugin.cancel(id: id);
      }
    }
    for (final prayer in plan.values) {
      final at = prayer.at.toUtc();
      final city = l10n.cityName(settings.prayer!.city);
      final planned = (
        at,
        prayer.time.toUtc(),
        city,
        settings.usesEasternDigits,
      );
      if (_prayers[prayer.id] == planned) continue;
      await _schedulePrayer(prayer, at, city, settings, l10n);
      _prayers[prayer.id] = planned;
    }
  }

  /// Says the real time of the prayer, so that a late delivery stays true.
  Future<void> _schedulePrayer(
    PlannedPrayer prayer,
    DateTime at,
    String city,
    AppSettings settings,
    AppLocalizations l10n,
  ) async {
    final before = prayer.time.difference(prayer.at);
    final name = l10n.prayerName(prayer.prayer);
    final title = before == Duration.zero
        ? l10n.prayerNowTitle(name)
        : l10n.prayerSoonTitle(name);
    final body = l10n.prayerAlertBody(l10n.timeOf(prayer.time, settings), city);
    // Long enough to be seen, and gone before it is old news.
    final kept = before == Duration.zero
        ? const Duration(minutes: 45)
        : before + const Duration(minutes: 15);
    await _plugin.zonedSchedule(
      id: prayer.id,
      title: title,
      body: body,
      payload: NotificationTarget.prayerPayload,
      scheduledDate: _momentOf(at),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'prayer_times',
          l10n.prayerChannel,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          timeoutAfter: kept.inMilliseconds,
        ),
      ),
      androidScheduleMode: await _scheduleMode(),
    );
  }

  Future<void> _syncNudges(
    AppDatabase db,
    AppSettings settings,
    ContentLibrary content,
    DateTime now,
    AppLocalizations l10n,
    Set<int> pending,
  ) async {
    final plan = {
      for (final n in planNudges(
        now: now,
        settings: settings,
        content: content,
        seed: Rotation.parse(await db.readValue(rotationKey))?.seed ?? 0,
      ))
        n.id: n,
    };
    for (final id in pending) {
      if (isNudgeId(id) && !plan.containsKey(id)) {
        _nudges.remove(id);
        await _plugin.cancel(id: id);
      }
    }
    for (final nudge in plan.values) {
      final at = nudge.at.toUtc();
      // The digits are part of the reference under a verse.
      final planned = (at, nudge.dhikr?.id, settings.usesEasternDigits);
      if (_nudges[nudge.id] == planned) continue;
      await _scheduleNudge(nudge, at, settings, l10n);
      _nudges[nudge.id] = planned;
    }
  }

  /// The whole text of the dhikr, opening its page. The Friday reminder only
  /// invites to read.
  Future<void> _scheduleNudge(
    PlannedNudge nudge,
    DateTime at,
    AppSettings settings,
    AppLocalizations l10n,
  ) async {
    final dhikr = nudge.dhikr;
    final title = dhikr == null
        ? l10n.fridayNotificationTitle
        : [l10n.kindName(dhikr), ?l10n.occasionOf(dhikr)].join(' · ');
    final full = dhikr == null
        ? l10n.fridayBody(_dayNumber(nudge.at))
        : _wordsOf(dhikr, settings, l10n);
    await _plugin.zonedSchedule(
      id: nudge.id,
      title: title,
      body: full,
      payload: dhikr == null
          ? NotificationTarget.chapterPayload(Chapter.duas)
          : NotificationTarget.dhikrPayload(dhikr.id),
      scheduledDate: _momentOf(at),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'dhikr_dua',
          l10n.nudgeChannel,
          category: AndroidNotificationCategory.reminder,
          visibility: NotificationVisibility.private,
          styleInformation: BigTextStyleInformation(full),
          actions: [
            if (dhikr != null)
              AndroidNotificationAction(
                shareActionId,
                l10n.share,
                showsUserInterface: true,
              ),
          ],
        ),
      ),
      androidScheduleMode: await _scheduleMode(),
    );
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

  Future<void> _schedule(
    int id,
    WirdKind kind,
    DateTime at,
    AppLocalizations l10n, {
    required bool withSnooze,
  }) async => _plugin.zonedSchedule(
    id: id,
    title: l10n.wirdCallTitle(kind, _dayNumber(at.toLocal())),
    body: l10n.wirdCallBody(kind, _dayNumber(at.toLocal())),
    payload: kind.category,
    // An absolute moment. A change of time zone triggers a new plan.
    scheduledDate: _momentOf(at),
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

/// Which day [at] is, so that the words change from day to day and a new plan
/// of the same day keeps them.
int _dayNumber(DateTime at) => daysBetween('2000-01-01', dayKey(at));

/// The moment to schedule. The plan was made a little earlier, and one that has
/// come in the meantime is refused by the plugin, which would stop all the
/// notifications after it. It arrives a few seconds late instead.
tz.TZDateTime _momentOf(DateTime at) {
  final soon = DateTime.now().add(const Duration(seconds: 5));
  return tz.TZDateTime.from(at.isBefore(soon) ? soon : at, tz.UTC);
}
