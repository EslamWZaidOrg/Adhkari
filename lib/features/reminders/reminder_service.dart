import 'package:adhkari/app/labels.dart';
import 'package:adhkari/core/app_info.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/core/inbox.dart';
import 'package:adhkari/features/inbox/inbox_store.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/share_text.dart';
import 'package:adhkari/features/lock_card/lock_card.dart';
import 'package:adhkari/features/reminders/adhan_plan.dart';
import 'package:adhkari/features/reminders/message_planner.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/notification_labels.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/nudge_planner.dart';
import 'package:adhkari/features/reminders/planned_alarms.dart';
import 'package:adhkari/features/reminders/popup_plan.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/reminder_planner.dart';
import 'package:adhkari/features/reminders/season_planner.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/reminders/share_planner.dart';
import 'package:adhkari/features/suggestions/suggestion_labels.dart';
import 'package:adhkari/features/reminders/voice/voice_channel.dart';
import 'package:adhkari/features/reminders/voice/voice_config.dart';
import 'package:adhkari/features/reminders/voice/voice_plan.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

const _snoozeAction = 'snooze';
const _startAction = 'start';
const _testId = 990;
const _laterTestId = 991;
const _libraryNewsId = 980;
const _voiceTryId = 992;

/// The channel of news, also of those that come by push (server/src/push.ts
/// and the manifest name it too).
const newsChannel = 'library_news_v2';
const _pinnedId = 970;

/// Sounds of the app's own, in res/raw: one for the adhkar and another for the
/// prayers, so that each is known without looking. A channel keeps the sound
/// it was made with, so these have new names.
const _adhkarSound = RawResourceAndroidNotificationSound('adhkar_tone');
const _prayerSound = RawResourceAndroidNotificationSound('prayer_tone');
const _oldChannels = [
  'reminders',
  'app_message',
  'share_pictures',
  'prayer_times',
  'dhikr_dua',
  'library_news',
];

/// The same sounds in the app bundle of the iPhone.
const _adhkarSoundFile = 'adhkar_tone.wav';
const _prayerSoundFile = 'prayer_tone.wav';

/// The sets of buttons of an iPhone notification, made once at the start.
const _categoryStartSnooze = 'start_snooze';
const _categoryStart = 'start';
const _categorySnooze = 'snooze';
const _categoryShare = 'share';

const _testDelay = Duration(minutes: 1);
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
  await service.initialize(
    onOpen: (_) {},
    l10n: lookupAppLocalizations(settings.language.locale),
  );
  await service.snooze(
    kind,
    DateTime.now(),
    lookupAppLocalizations(settings.language.locale),
  );
}

class ReminderService {
  final _plugin = FlutterLocalNotificationsPlugin();

  final _alarms = const PlannedAlarms();

  final _popups = const PopupChannel();

  final _voice = const VoiceChannel();

  /// What is scheduled, with a mark of its time and words. Null until the marks
  /// of the last start are read: those whose alarm is gone, as after a force
  /// stop, are not among them and are scheduled again.
  Map<int, String>? _scheduled;

  /// How many notifications are scheduled before the marks are stored, so that
  /// a plan cut short is not all done again.
  static const _saveEvery = 20;

  /// The plugin works on the thread that draws the screen. A breath between two
  /// lets it draw and answer touches.
  static const _breath = Duration(milliseconds: 8);

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation();

  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation();

  /// [l10n] names the buttons of iPhone notifications, which are fixed at the
  /// start; Android takes them from each notification.
  Future<void> initialize({
    required void Function(NotificationTarget) onOpen,
    AppLocalizations? l10n,
  }) => _plugin.initialize(
    settings: InitializationSettings(
      android: const AndroidInitializationSettings('ic_notification'),
      iOS: DarwinInitializationSettings(
        // Permission is asked for later, from the reminders screen.
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
        notificationCategories: l10n == null ? const [] : _categoriesOf(l10n),
      ),
    ),
    onDidReceiveNotificationResponse: (response) {
      final target = _targetOf(response);
      if (target != null) onOpen(target);
    },
    onDidReceiveBackgroundNotificationResponse: onReminderAction,
  );

  static List<DarwinNotificationCategory> _categoriesOf(AppLocalizations l10n) {
    DarwinNotificationAction opening(String id, String title) =>
        DarwinNotificationAction.plain(
          id,
          title,
          options: {DarwinNotificationActionOption.foreground},
        );
    final start = opening(_startAction, l10n.start);
    // Not in the foreground: the app is not opened to remind later.
    final snooze = DarwinNotificationAction.plain(_snoozeAction, l10n.snooze);
    return [
      DarwinNotificationCategory(
        _categoryStartSnooze,
        actions: [start, snooze],
      ),
      DarwinNotificationCategory(_categoryStart, actions: [start]),
      DarwinNotificationCategory(_categorySnooze, actions: [snooze]),
      DarwinNotificationCategory(
        _categoryShare,
        actions: [opening(shareActionId, l10n.share)],
      ),
    ];
  }

  static NotificationTarget? _targetOf(NotificationResponse? response) =>
      NotificationTarget.parse(response?.payload, actionId: response?.actionId);

  /// The channels of the versions before the sounds, which would stay in the
  /// system settings for nothing.
  Future<void> dropOldChannels() async {
    for (final id in _oldChannels) {
      await _attempt(
        'old channel',
        () async => _android?.deleteNotificationChannel(channelId: id),
      );
    }
  }

  /// Where the notification that started the app leads, if any.
  Future<NotificationTarget?> launchTarget() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (!(details?.didNotificationLaunchApp ?? false)) return null;
    return _targetOf(details!.notificationResponse);
  }

  Future<bool> isAllowed() async => isIOS
      ? (await _ios?.checkPermissions())?.isEnabled ?? false
      : await _android?.areNotificationsEnabled() ?? false;

  Future<bool> requestPermission() async => isIOS
      ? await _ios?.requestPermissions(alert: true, sound: true) ?? false
      : await _android?.requestNotificationsPermission() ?? false;

  /// Whether alarms may be exact. Always so on Android 11 and older. Android 12
  /// and newer need a permission that the user gives in the system settings.
  Future<bool> isExactAllowed() async =>
      isIOS || (await _android?.canScheduleExactNotifications() ?? false);

  /// Opens the page of that permission and waits for the user to come back.
  Future<bool> requestExact() async =>
      await _android?.requestExactAlarmsPermission() ?? false;

  /// Without the permission Android 12 and newer deliver within an hour. Older
  /// versions could hold an inexact alarm for many hours.
  Future<AndroidScheduleMode> _scheduleMode() async {
    var exact = false;
    await _attempt('exact alarms', () async => exact = await isExactAllowed());
    return exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// One step that fails must never cost the ones after it.
  Future<void> _attempt(String what, Future<void> Function() step) async {
    try {
      await step();
    } on Object catch (e) {
      debugPrint('Notifications, $what: $e');
    }
  }

  Future<void> openSettings() async => _plugin.openAppNotificationSettings();

  Future<void> sendTest(AppLocalizations l10n) => _plugin.show(
    id: _testId,
    title: l10n.testTitle,
    body: l10n.testBody,
    // Leads home, so that no welcome card covers the result of the test.
    payload: 'test',
    notificationDetails: _details(l10n, withSnooze: false, withStart: false),
  );

  /// Replaces all planned notifications with an up-to-date plan, the soonest
  /// first, so that a plan cut short still has the nearest ones.
  Future<void> sync({
    required AppDatabase db,
    required AppSettings settings,
    required ContentLibrary content,
    required DateTime now,
  }) async {
    final l10n = lookupAppLocalizations(settings.language.locale);
    final mode = await _scheduleMode();
    final scheduled = _scheduled ??= await _alarms.load();
    final facts = await loadReminderFacts(
      db: db,
      settings: settings,
      content: content,
      now: now,
    );
    final all = planAll(
      now: now,
      settings: settings,
      content: content,
      facts: facts,
    );
    // First, because it is quick: a short run in the background must not end
    // before the adhan is planned. Android plays these itself, and knows them
    // further ahead than the notifications reach.
    if (!isIOS) {
      final native = [
        for (final p in allPrayerAlerts(
          now,
          settings,
          recordings: facts.recordedAdhan,
          days: nativePrayerDays,
        ))
          Planned(p.id, p.at, p),
      ];
      await _attempt(
        'the adhan',
        () => const AdhanChannel().plan([
          for (final item in dueAdhans(native, now))
            adhanItem(item, settings, l10n),
        ]),
      );
      await _attempt(
        'the spoken',
        () => _voice.plan(
          voiceConfig(
            all: native,
            now: now,
            settings: settings,
            content: content,
            l10n: l10n,
          ),
        ),
      );
    }
    // On Android an adhan and a spoken prayer time are not notifications: the
    // app plays them itself.
    final due = [
      for (final item in upcoming(all, now))
        if (isIOS || !(isAdhan(item) || isSpoken(item))) item,
    ];
    final plan = soonest(due, isIOS ? iosPlanLimit : null);
    // The sound files of an iPhone notification have to be there beforehand.
    final sounds = isIOS
        ? await _voice.prepare(_spokenIn(plan, settings))
        : const <String, String>{};
    final late = lateIds(all, now);
    // For the page of notifications: what is about to ring, and what was due.
    await _attempt('the inbox', () async {
      await keepInboxPlan(
        db,
        [
          for (final item in [
            ...plan,
            if (!isIOS)
              ...upcoming(
                all,
                now,
              ).where((item) => isAdhan(item) || isSpoken(item)),
          ])
            if (isInboxNotification(item.id))
              _inboxEntry(item, _noticeOf(item, settings, l10n)),
        ],
        now,
        allowed: await isAllowed(),
      );
    });
    final ids = {for (final p in plan) p.id};
    var pending = <int>{};
    await _attempt('the pending ones', () async {
      pending = {
        for (final p in await _plugin.pendingNotificationRequests()) p.id,
      };
    });
    for (final id in pending) {
      if (isPlannedId(id) && !ids.contains(id) && !late.contains(id)) {
        scheduled.remove(id);
        await _attempt('cancel $id', () => _plugin.cancel(id: id));
      }
    }
    for (final kind in WirdKind.timed) {
      if (settings.muted ||
          facts.completed.contains(kind) ||
          !settings.reminders[kind]!.enabled) {
        await _attempt(
          'cancel a snoozed one',
          () => _plugin.cancel(id: snoozeId(kind)),
        );
      }
      if (facts.completed.contains(kind)) {
        await _attempt('dismiss', () => _dismissShown(kind));
      }
    }
    if (isIOS) {
      // A new spoken dhikr takes the place of the old ones: no pile.
      await _attempt('dismiss the spoken', () async {
        for (final n in await _plugin.getActiveNotifications()) {
          final id = n.id;
          if (id == null || id < voiceIdBase || id >= voiceIdBase + 100) {
            continue;
          }
          scheduled.remove(id);
          await _plugin.cancel(id: id);
        }
      });
    }
    var added = 0;
    for (final item in plan) {
      await _attempt('${item.id}', () async {
        final notice = _noticeOf(item, settings, l10n, sounds);
        final mark = markOf(
          [
            appVersion,
            mode.name,
            item.at.toUtc().toIso8601String(),
            notice.title,
            notice.body,
            notice.payload,
            ?notice.sound,
          ].join('|'),
        );
        if (scheduled[item.id] == mark) return;
        await _set(item.id, item.at.toUtc(), notice, mode);
        scheduled[item.id] = mark;
        if (++added % _saveEvery == 0) await _alarms.save(scheduled);
        await Future<void>.delayed(_breath);
      });
    }
    scheduled.removeWhere((id, _) => !ids.contains(id));
    await _alarms.save(scheduled);
    await dropOldChannels();
    await _attempt('the pinned one', () => _pin(settings, content, now, l10n));
    if (!isIOS) {
      await _attempt(
        'the lock screen',
        () => syncLockCard(
          db: db,
          settings: settings,
          content: content,
          now: now,
        ),
      );
    }
    await _popups.plan([
      for (final p in popupPlan(now, settings, content))
        (at: p.at, text: _wordsOf(p.dhikr, settings, l10n)),
    ]);
  }

  static InboxEntry _inboxEntry(Planned item, _Notice notice) => InboxEntry(
    id: 'p:${item.id}:${item.at.millisecondsSinceEpoch}',
    kind: switch (item.source) {
      PlannedPrayer() => InboxKind.prayer,
      PlannedSeason() || PlannedFasting() => InboxKind.season,
      PlannedReminder() || PlannedAgain() || MyWirdDue() => InboxKind.wird,
      AfterPrayerDue() => InboxKind.afterPrayer,
      ReviewsDue() => InboxKind.review,
      KhatmaDue() => InboxKind.khatma,
      QuranDue() => InboxKind.quran,
      PlannedShare() => InboxKind.share,
      PlannedMessage() => InboxKind.note,
      PlannedNudge() => InboxKind.dhikr,
      _ => InboxKind.reminder,
    },
    at: item.at.toUtc(),
    title: notice.title,
    body: notice.body,
    payload: notice.payload,
  );

  /// Shows and says one spoken dhikr now. "ok", "quiet", "noVoice" or
  /// "blocked", as [VoiceChannel.tryNow] says.
  Future<String> tryVoice(
    AppSettings settings,
    ContentLibrary content,
    AppLocalizations l10n,
  ) async {
    final phrases = chosenPhrases(content, settings.voice);
    if (phrases.isEmpty) return 'blocked';
    final dhikr = phrases.first;
    if (!isIOS) {
      return _voice.tryNow({
        ...voicePhraseItem(dhikr, l10n),
        'speak': settings.voice.speak,
        'volume': settings.voice.volume / 100,
        'channel': l10n.voiceChannel,
      });
    }
    final item = Planned(_voiceTryId, DateTime.now(), VoiceDue(dhikr));
    final sounds = await _voice.prepare(_spokenIn([item], settings));
    final notice = _noticeOf(item, settings, l10n, sounds);
    await _plugin.show(
      id: _voiceTryId,
      title: notice.title,
      body: notice.body,
      payload: notice.payload,
      notificationDetails: notice.details,
    );
    return settings.voice.speak && !sounds.containsKey(voiceKey(dhikr.id))
        ? 'noVoice'
        : 'ok';
  }

  /// The phrases that [plan] says aloud.
  List<VoicePhrase> _spokenIn(List<Planned> plan, AppSettings settings) {
    final phrases = <String, String>{};
    for (final item in plan) {
      switch (item.source) {
        case VoiceDue(:final dhikr) when settings.voice.speak:
          phrases[voiceKey(dhikr.id)] = dhikr.text;
        case final PlannedPrayer prayer when prayer.sound == PrayerSound.voice:
          final spoken = spokenPrayer(prayer);
          phrases[spoken.key] = spoken.text;
        case _:
      }
    }
    return [
      for (final MapEntry(:key, :value) in phrases.entries)
        (key: key, text: value),
    ];
  }

  /// A dhikr that stays in the shade, changing a few times a day.
  Future<void> _pin(
    AppSettings settings,
    ContentLibrary content,
    DateTime now,
    AppLocalizations l10n,
  ) async {
    final dhikr = settings.pinned && !settings.muted && !isIOS
        ? dhikrOfSlot(shortDhikrPool(content), now)
        : null;
    if (dhikr == null) return _plugin.cancel(id: _pinnedId);
    final words = _wordsOf(dhikr, settings, l10n);
    await _plugin.show(
      id: _pinnedId,
      title: l10n.kindName(dhikr),
      body: words,
      payload: NotificationTarget.dhikrPayload(dhikr.id),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'pinned_dhikr',
          l10n.pinnedSwitch,
          importance: Importance.low,
          priority: Priority.low,
          ongoing: true,
          autoCancel: false,
          playSound: false,
          enableVibration: false,
          onlyAlertOnce: true,
          showWhen: false,
          visibility: NotificationVisibility.public,
          styleInformation: BigTextStyleInformation(words),
        ),
      ),
    );
  }

  Future<void> _set(
    int id,
    DateTime at,
    _Notice notice,
    AndroidScheduleMode mode,
  ) async {
    Future<void> schedule(AndroidScheduleMode mode) => _plugin.zonedSchedule(
      id: id,
      title: notice.title,
      body: notice.body,
      payload: notice.payload,
      // An absolute moment. A change of time zone triggers a new plan.
      scheduledDate: _momentOf(at),
      notificationDetails: notice.details,
      androidScheduleMode: mode,
    );
    try {
      await schedule(mode);
    } on PlatformException {
      // The permission for exact alarms can be taken back at any time.
      if (mode == AndroidScheduleMode.inexactAllowWhileIdle) rethrow;
      await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
    }
  }

  /// A real alarm in a minute, so that the whole way of a reminder is tried,
  /// with the app closed too.
  Future<void> scheduleTest(AppLocalizations l10n) async => _set(
    _laterTestId,
    DateTime.now().add(_testDelay),
    _Notice(
      title: l10n.testTitle,
      body: l10n.testBody,
      payload: 'test',
      details: _details(l10n, withSnooze: false, withStart: false),
    ),
    await _scheduleMode(),
  );

  /// Says what is new in the library, the newest first in [news], with the
  /// small [picture] of the first. A tap opens it, or the list of several.
  Future<void> showLibraryNews(
    List<LibraryItem> news,
    Uint8List? picture,
    AppSettings settings,
    AppLocalizations l10n,
  ) {
    final one = news.length == 1;
    final title = one
        ? news.first.title
        : l10n.libraryNewsMany(news.length, settings.number(news.length));
    final body = one
        ? l10n.libraryNewsOne
        : news.take(3).map((item) => item.title).join('\n');
    final bitmap = picture == null ? null : ByteArrayAndroidBitmap(picture);
    return _plugin.show(
      id: _libraryNewsId,
      title: title,
      body: body,
      payload: NotificationTarget.libraryPayload(one ? news.first.id : ''),
      notificationDetails: NotificationDetails(
        iOS: _darwin(_adhkarSoundFile),
        android: AndroidNotificationDetails(
          newsChannel,
          l10n.libraryNewsSwitch,
          sound: _adhkarSound,
          category: AndroidNotificationCategory.recommendation,
          largeIcon: bitmap,
          styleInformation: one && bitmap != null
              ? BigPictureStyleInformation(bitmap, hideExpandedLargeIcon: true)
              : BigTextStyleInformation(body),
        ),
      ),
    );
  }

  /// A message of the owner, notified by the phone itself.
  Future<void> showMessage(
    RemoteMessage message,
    AppSettings settings,
    AppLocalizations l10n,
  ) {
    final language = settings.language.code;
    return showNews(
      id: message.id,
      title: message.title(language),
      body: message.body(language),
      action: message.action,
      l10n: l10n,
    );
  }

  /// One news of the owner. [id] is its tag, and the number is 0, as Android
  /// shows a push: so that the two replace each other and are never both there.
  Future<void> showNews({
    required String id,
    required String title,
    required String body,
    required RemoteAction? action,
    required AppLocalizations l10n,
  }) => _plugin.show(
    id: 0,
    title: title,
    body: body,
    payload: NotificationTarget.messagePayload(action),
    notificationDetails: NotificationDetails(
      iOS: _darwin(_adhkarSoundFile),
      android: AndroidNotificationDetails(
        newsChannel,
        l10n.libraryNewsSwitch,
        tag: id,
        sound: _adhkarSound,
        category: AndroidNotificationCategory.recommendation,
        styleInformation: BigTextStyleInformation(body),
      ),
    ),
  );

  /// Whether the user switched the channel of news off in the system settings.
  Future<bool> isNewsBlocked() async =>
      (await _android?.getNotificationChannels())?.any(
        (c) => c.id == newsChannel && c.importance == Importance.none,
      ) ??
      false;

  /// Made ahead, so that a push finds it while the app is closed.
  Future<void> createNewsChannel(AppLocalizations l10n) async =>
      _android?.createNotificationChannel(
        AndroidNotificationChannel(
          newsChannel,
          l10n.libraryNewsSwitch,
          sound: _adhkarSound,
        ),
      );

  _Notice _noticeOf(
    Planned item,
    AppSettings settings,
    AppLocalizations l10n, [
    Map<String, String> sounds = const {},
  ]) {
    final day = _dayNumber(item.at);
    switch (item.source) {
      case final PlannedReminder reminder:
        return _Notice(
          title: l10n.wirdCallTitle(reminder.kind, day),
          body: l10n.wirdCallBody(reminder.kind, day),
          payload: reminder.kind.category,
          // The second reminder takes the place of "remind me later".
          details: _details(
            l10n,
            withSnooze: settings.reminders[reminder.kind]!.again == 0,
          ),
        );
      case PlannedAgain(:final kind):
        return _Notice(
          title: l10n.remAgainTitle(l10n.wirdName(kind)),
          body: l10n.remAgainBody,
          payload: kind.category,
          details: _details(l10n, withSnooze: false),
        );
      case PlannedFasting(:final reasons):
        return _Notice(
          title: l10n.remFastTitle,
          body: l10n.remFastBody(
            [
              for (final reason in reasons)
                switch (reason) {
                  FastingReason.monday => l10n.remFastMonday,
                  FastingReason.thursday => l10n.remFastThursday,
                  FastingReason.whiteDay => l10n.remFastWhite,
                },
            ].join(l10n.remFastAnd),
          ),
          // Not a known target, so it leads home.
          payload: 'season',
          details: _details(l10n, withSnooze: false, withStart: false),
        );
      case AfterPrayerDue(:final prayer):
        return _Notice(
          title: l10n.wirdName(WirdKind.afterPrayer),
          body: l10n.afterPrayerCall(l10n.prayerName(prayer), day),
          payload: WirdKind.afterPrayer.category,
          details: _details(l10n, withSnooze: false),
        );
      case MyWirdDue():
        return _Notice(
          title: l10n.myWirdCallTitle(day),
          body: l10n.myWirdCallBody(day),
          payload: NotificationTarget.myWirdPayload,
          details: _details(l10n, withSnooze: false),
        );
      case ReviewsDue():
        return _Notice(
          title: l10n.reviewCallTitle(day),
          body: l10n.reviewCallBody(day),
          payload: NotificationTarget.memorizePayload,
          details: _details(l10n, withSnooze: false),
        );
      case KhatmaDue():
        return _Notice(
          title: l10n.khatmaNotifyTitle,
          body: l10n.khatmaNotifyBody,
          payload: NotificationTarget.khatmaPayload,
          details: _details(l10n, withSnooze: false, withStart: false),
        );
      case QuranDue():
        return _Notice(
          title: l10n.qhNotifyTitle,
          body: l10n.qhNotifyBody,
          payload: NotificationTarget.quranPayload,
          details: _details(l10n, withSnooze: false, withStart: false),
        );
      case final PlannedPrayer prayer:
        return _prayerNotice(prayer, settings, l10n, sounds);
      case VoiceDue(:final dhikr):
        // Without an Arabic voice the calm tone, not silence.
        final sound = settings.voice.speak
            ? sounds[voiceKey(dhikr.id)] ?? _adhkarSoundFile
            : null;
        return _Notice(
          title: l10n.voiceNotifyTitle,
          body: dhikr.text,
          payload: NotificationTarget.dhikrPayload(dhikr.id),
          sound: sound,
          // Only an iPhone plans these here.
          details: NotificationDetails(
            iOS: DarwinNotificationDetails(
              sound: sound,
              presentSound: sound != null,
              threadIdentifier: 'voice',
            ),
          ),
        );
      case final PlannedSeason season:
        return _seasonNotice(season, settings, l10n);
      case final PlannedShare share:
        return _shareNotice(share, settings, l10n);
      case final PlannedMessage message:
        return _messageNotice(message, settings, l10n);
      case final PlannedNudge nudge:
        return _nudgeNotice(nudge, settings, l10n);
      case final other:
        throw StateError('Unknown notification $other');
    }
  }

  /// A whole dhikr, or a friendly word that leads to the waiting wird.
  _Notice _messageNotice(
    PlannedMessage message,
    AppSettings settings,
    AppLocalizations l10n,
  ) {
    final day = _dayNumber(message.at);
    final dhikr = message.dhikr;
    final heading = l10n.messageTitle(day);
    final body = dhikr == null
        ? l10n.messageAbout(l10n.wirdName(message.wird!), day)
        : _wordsOf(dhikr, settings, l10n);
    return _Notice(
      title: dhikr == null ? heading : '$heading · ${l10n.kindName(dhikr)}',
      body: body,
      payload: dhikr == null
          ? message.wird!.category
          : NotificationTarget.dhikrPayload(dhikr.id),
      details: NotificationDetails(
        iOS: _darwin(
          _adhkarSoundFile,
          category: dhikr == null ? null : _categoryShare,
        ),
        android: AndroidNotificationDetails(
          'app_message_v2',
          l10n.msgSwitch,
          sound: _adhkarSound,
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
    );
  }

  /// Says that the picture is ready and how its text begins. A tap opens the
  /// share sheet of that record.
  _Notice _shareNotice(
    PlannedShare share,
    AppSettings settings,
    AppLocalizations l10n,
  ) {
    final full = _wordsOf(share.dhikr, settings, l10n);
    return _Notice(
      title: switch (share.slot) {
        final ShareSlot slot => l10n.weeklyTitle(slot, _dayNumber(share.at)),
        null => l10n.shareCall(share.dhikr, _dayNumber(share.at)),
      },
      body: full,
      payload: NotificationTarget.sharePayload(share.dhikr.id),
      details: NotificationDetails(
        iOS: _darwin(_adhkarSoundFile),
        android: AndroidNotificationDetails(
          'share_pictures_v2',
          l10n.dailyPictures,
          sound: _adhkarSound,
          category: AndroidNotificationCategory.reminder,
          styleInformation: BigTextStyleInformation(full),
        ),
      ),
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

  /// Says the real time of the prayer, so that a late delivery stays true.
  _Notice _prayerNotice(
    PlannedPrayer prayer,
    AppSettings settings,
    AppLocalizations l10n,
    Map<String, String> sounds,
  ) {
    // Without an Arabic voice the tone is heard instead.
    final spoken = prayer.sound == PrayerSound.voice
        ? sounds[spokenPrayer(prayer).key]
        : null;
    final before = prayer.time.difference(prayer.at);
    final name = l10n.prayerName(prayer.prayer);
    // Long enough to be seen, and gone before it is old news.
    final kept = !prayer.early
        ? const Duration(minutes: 45)
        // The one at the time of the prayer takes its place.
        : settings.prayerAlerts.heardAt(prayer.prayer) != PrayerSound.none
        ? before
        : before + const Duration(minutes: 15);
    return _Notice(
      title: prayer.early
          ? l10n.prayerSoonTitle(name)
          : l10n.prayerNowTitle(name),
      body: l10n.prayerAlertBody(
        l10n.timeOf(prayer.time, settings),
        l10n.cityName(settings.prayer!.city),
      ),
      // Only an iPhone gets here with an adhan: its notification holds the
      // beginning, and a tap plays the whole of it.
      sound: spoken,
      payload: prayer.sound.isAdhan
          ? NotificationTarget.adhanPayload(prayer.sound)
          : NotificationTarget.prayerPayload,
      details: NotificationDetails(
        iOS: _darwin(
          prayer.sound.isAdhan
              ? '${prayer.sound.file}.caf'
              : spoken ?? _prayerSoundFile,
          level: InterruptionLevel.timeSensitive,
        ),
        android: AndroidNotificationDetails(
          'prayer_times_v2',
          l10n.prayerChannel,
          sound: _prayerSound,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          timeoutAfter: kept.inMilliseconds,
        ),
      ),
    );
  }

  /// Says the real time of fajr or maghrib. A tap opens the card at home.
  _Notice _seasonNotice(
    PlannedSeason season,
    AppSettings settings,
    AppLocalizations l10n,
  ) {
    final time = l10n.timeOf(season.time, settings);
    final (title, body) = switch (season.kind) {
      SeasonReminder.suhoor => (
        l10n.seasonSuhoorTitle,
        l10n.seasonSuhoorBody(time),
      ),
      SeasonReminder.iftar => (
        l10n.seasonIftarTitle,
        l10n.seasonIftarBody(time),
      ),
      SeasonReminder.friday => (
        l10n.seasonFridayTitle,
        l10n.seasonFridayBody(time),
      ),
      SeasonReminder.imsak => (
        l10n.remImsakTitle(
          season.time.difference(season.at).inMinutes,
          settings.number(season.time.difference(season.at).inMinutes),
        ),
        l10n.seasonSuhoorBody(time),
      ),
    };
    return _Notice(
      title: title,
      body: body,
      // Not a known target, so it leads home.
      payload: 'season',
      details: _details(l10n, withSnooze: false, withStart: false),
    );
  }

  /// The whole text of the dhikr, opening its page. The Friday reminder only
  /// invites to read.
  _Notice _nudgeNotice(
    PlannedNudge nudge,
    AppSettings settings,
    AppLocalizations l10n,
  ) {
    final dhikr = nudge.dhikr;
    final title = dhikr == null
        ? l10n.fridayNotificationTitle
        : [l10n.kindName(dhikr), ?l10n.occasionOf(dhikr)].join(' · ');
    final full = dhikr == null
        ? l10n.fridayBody(_dayNumber(nudge.at))
        : _wordsOf(dhikr, settings, l10n);
    return _Notice(
      title: title,
      body: full,
      payload: dhikr == null
          ? NotificationTarget.chapterPayload(Chapter.duas)
          : NotificationTarget.dhikrPayload(dhikr.id),
      details: NotificationDetails(
        iOS: _darwin(
          _adhkarSoundFile,
          category: dhikr == null ? null : _categoryShare,
        ),
        android: AndroidNotificationDetails(
          'dhikr_dua_v2',
          l10n.nudgeChannel,
          sound: _adhkarSound,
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
    );
  }

  /// Removes a reminder that is still in the notification shade.
  Future<void> _dismissShown(WirdKind kind) async {
    final shown =
        (isIOS
            ? await _plugin.getActiveNotifications()
            : await _android?.getActiveNotifications()) ??
        const [];
    for (final n in shown) {
      final id = n.id;
      if (id != null &&
          (reminderIds(kind).contains(id) || againIds(kind).contains(id))) {
        await _plugin.cancel(id: id);
      }
    }
  }

  /// A snoozed reminder has no snooze button, so a wird never gets more than
  /// two reminders a day.
  Future<void> snooze(
    WirdKind kind,
    DateTime now,
    AppLocalizations l10n,
  ) async {
    final at = now.add(_snoozeTime);
    final day = _dayNumber(at.toLocal());
    await _set(
      snoozeId(kind),
      at,
      _Notice(
        title: l10n.wirdCallTitle(kind, day),
        body: l10n.wirdCallBody(kind, day),
        payload: kind.category,
        details: _details(l10n, withSnooze: false),
      ),
      await _scheduleMode(),
    );
  }

  NotificationDetails _details(
    AppLocalizations l10n, {
    required bool withSnooze,
    bool withStart = true,
  }) => NotificationDetails(
    iOS: _darwin(
      _adhkarSoundFile,
      category: switch ((withStart, withSnooze)) {
        (true, true) => _categoryStartSnooze,
        (true, false) => _categoryStart,
        (false, true) => _categorySnooze,
        (false, false) => null,
      },
    ),
    android: AndroidNotificationDetails(
      'reminders_v2',
      l10n.reminderChannel,
      sound: _adhkarSound,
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

/// Shown and sounding also while the app is open, as on Android.
DarwinNotificationDetails _darwin(
  String sound, {
  String? category,
  InterruptionLevel? level,
}) => DarwinNotificationDetails(
  sound: sound,
  categoryIdentifier: category,
  interruptionLevel: level,
);

class _Notice {
  const _Notice({
    required this.title,
    required this.body,
    required this.payload,
    required this.details,
    this.sound,
  });

  /// The rendered voice of an iPhone, which can change while the words do not.
  final String? sound;

  final String title;
  final String body;
  final String payload;
  final NotificationDetails details;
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
