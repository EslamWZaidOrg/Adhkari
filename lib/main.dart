import 'dart:async';

import 'package:adhkari/features/stats/usage_counts.dart';
import 'package:adhkari/app/adhkari_app.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/app_info.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/features/inbox/inbox_store.dart';
import 'package:adhkari/features/push/firebase_gateway.dart';
import 'package:adhkari/features/push/push_config.dart';
import 'package:adhkari/features/push/push_providers.dart';
import 'package:adhkari/features/push/push_sync.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/remote/remote_news.dart';
import 'package:adhkari/features/remote/remote_store.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/library_cache.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/sync.dart';
import 'package:adhkari/features/online_library/library_news.dart';
import 'package:adhkari/features/online_library/library_repository.dart';
import 'package:adhkari/features/reminders/link_opener.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/features/widget/home_widget_sync.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:material_ui/material_ui.dart';

const _isProduction = appFlavor == 'prod';

Future<ContentLibrary> _loadContent() async => ContentLibrary.parse(
  await rootBundle.loadString(
    'assets/content/${_isProduction ? 'prod' : 'dev'}/adhkar.json',
  ),
);

/// Null while there are no Firebase values for this app.
Future<PushGateway?> _loadPush() async {
  final config = PushConfig.parse(
    await rootBundle.loadString(pushConfigAsset),
    ios: isIOS,
    dev: !_isProduction,
  );
  return config == null ? null : FirebaseGateway(config);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(_licenses);

  final db = AppDatabase();
  final reminders = ReminderService();
  final content = await _loadContent();
  final settings = await AppSettings.load(db);
  // A tap can be delivered before the app is ready to open anything.
  final inbox = TargetInbox();
  final open = inbox.add;
  NotificationTarget? fromWidget(Uri? uri) => switch (uri) {
    null => null,
    // The notification of the adhan of Android.
    Uri(host: 'prayer') => const PrayerTarget(),
    // The spoken dhikr of Android.
    Uri(host: 'dhikr', pathSegments: [final id]) => DhikrTarget(id),
    _ => switch (kindFromWidgetUri(uri)) {
      final kind? => WirdTarget(kind),
      null => const HomeTarget(),
    },
  };

  NotificationTarget? launch;
  try {
    await reminders.initialize(
      onOpen: open,
      l10n: lookupAppLocalizations(settings.language.locale),
    );
    launch =
        await reminders.launchTarget() ??
        fromWidget(await HomeWidget.initiallyLaunchedFromHomeWidget());
    HomeWidget.widgetClicked.listen((uri) {
      if (fromWidget(uri) case final target?) open(target);
    });
  } on PlatformException catch (e) {
    // Reading must work even when notifications or widgets do not.
    debugPrint('Startup services failed: $e');
  }

  final push = await _loadPush();

  late final ProviderContainer container;
  final waiting = inbox.attach(
    (target) => container.read(linkOpenerProvider).open(target),
  );
  container = ProviderContainer(
    overrides: [
      launchTargetProvider.overrideWithValue(waiting ?? launch),
      pushGatewayProvider.overrideWithValue(push),
      databaseProvider.overrideWithValue(db),
      contentProvider.overrideWithValue(content),
      showsUnreviewedProvider.overrideWithValue(!_isProduction),
      initialSettingsProvider.overrideWithValue(settings),
      reminderServiceProvider.overrideWithValue(reminders),
      syncProvider.overrideWith((ref) {
        final queue = _SyncQueue(() => _syncAll(db, content, reminders));
        return queue.request;
      }),
    ],
  );

  runApp(
    UncontrolledProviderScope(container: container, child: const AdhkariApp()),
  );
}

/// Runs one sync at a time, and one more when something changed meanwhile.
class _SyncQueue {
  _SyncQueue(this._run);

  final Future<void> Function() _run;
  Future<void>? _running;
  bool _again = false;

  Future<void> request() {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _loop().whenComplete(() => _running = null);
  }

  Future<void> _loop() async {
    do {
      _again = false;
      await _run();
    } while (_again);
  }
}

Future<void> _syncAll(
  AppDatabase db,
  ContentLibrary content,
  ReminderService reminders,
) async {
  final now = DateTime.now();
  final settings = await AppSettings.load(db);
  // Each on its own: a widget that fails must not cost the reminders.
  Future<void> attempt(Future<void> Function() step) async {
    try {
      await step();
    } on Object catch (e) {
      debugPrint('Sync failed: $e');
    }
  }

  // First, because it is quick and the user may be looking at it.
  await attempt(
    () =>
        syncHomeWidget(db: db, settings: settings, content: content, now: now),
  );
  await attempt(
    () =>
        reminders.sync(db: db, settings: settings, content: content, now: now),
  );
}

/// Started without a window by TimeChangeReceiver.kt after the clock or the
/// time zone changes.
@pragma('vm:entry-point')
Future<void> syncInBackground() => _inBackground();

/// Started without a window by LibraryNewsJob.kt every few hours: the reminders
/// of the coming days, then the news of the library.
@pragma('vm:entry-point')
Future<void> refreshInBackground() => _inBackground(_tellLibraryNews);

/// Nothing is kept on the phone from here: the app may be open too, and only
/// one of them may write the folder of the library.
Future<void> _tellLibraryNews(
  AppDatabase db,
  ReminderService reminders,
  ContentLibrary content,
) async {
  final base = libraryBaseOf(libraryAddress);
  if (base == null) return;
  // Shares that could not be told when they were made.
  await sendCounts(db, HttpLibraryTransport(base), base, installs: false);
  final now = DateTime.now();
  // What the owner says holds also when there is no notification.
  final before = (await readRemote(db)).at(now);
  final remote = (await fetchRemote(
    db,
    HttpLibraryTransport(base),
    base,
    now,
  )).at(now);
  // The Hijri correction or the adhan switch changed: plan again.
  if (scheduleMark(before) != scheduleMark(remote)) {
    await _syncAll(db, content, reminders);
  }
  final allowed = await reminders.isAllowed();
  final settings = await AppSettings.load(db);
  // Also here: after an update the app may not be opened for long, and the
  // topics name its version.
  final push = await _loadPush();
  if (push != null) {
    await syncPush(
      db,
      push,
      wanted: allowed && settings.instantNews && !settings.muted,
      // Heals a phone that lost its subscriptions, though the app stays shut.
      again: true,
      topics: pushTopics(
        ios: isIOS,
        dev: !_isProduction,
        language: settings.language.code,
        version: appVersion,
        library: settings.libraryNews,
      ),
    );
  }
  if (!allowed) return;
  await checkRemoteNews(
    db: db,
    settings: settings,
    app: remote,
    platform: isIOS ? 'ios' : 'android',
    version: appVersion,
    now: now,
    show: (message) => reminders.showMessage(
      message,
      settings,
      lookupAppLocalizations(settings.language.locale),
    ),
  );
  if (!(remote.switches[RemoteFeature.library]?.on ?? true)) return;
  await checkLibraryNews(
    db: db,
    settings: settings,
    pushedSince: await pushedLibrarySince(db, now),
    repository: LibraryRepository(
      base,
      HttpLibraryTransport(base),
      LibraryCache(null),
    ),
    now: now,
    listed: (items) => storeAnnounced(db, items, now),
    show: (news, picture) async {
      final l10n = lookupAppLocalizations(settings.language.locale);
      await reminders.showLibraryNews(news, picture, settings, l10n);
      await storeLibraryNews(
        db,
        id: news.first.id,
        title: news.length == 1
            ? news.first.title
            : l10n.libraryNewsMany(news.length, settings.number(news.length)),
        body: news.length == 1
            ? l10n.libraryNewsOne
            : news.take(3).map((item) => item.title).join('\n'),
        payload: NotificationTarget.libraryPayload(
          news.length == 1 ? news.first.id : '',
        ),
        now: now,
      );
    },
  );
}

Future<void> _inBackground([
  Future<void> Function(AppDatabase, ReminderService, ContentLibrary)? then,
]) async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase();
  try {
    final reminders = ReminderService();
    await reminders.initialize(onOpen: (_) {});
    final content = await _loadContent();
    await _syncAll(db, content, reminders);
    await then?.call(db, reminders, content);
  } finally {
    await db.close();
    await const MethodChannel('adhkari/background').invokeMethod<void>('done');
  }
}

Stream<LicenseEntry> _licenses() async* {
  const assets = {
    'Amiri': 'assets/fonts/OFL-amiri.txt',
    'Amiri Quran': 'assets/fonts/OFL-amiriquran.txt',
    'IBM Plex Sans Arabic': 'assets/fonts/OFL-ibmplexsansarabic.txt',
    'Morning-And-Evening-Adhkar-DB': 'content/raw/seen-arabic/LICENSE',
    'Natural Earth (city list)': 'assets/legal/natural_earth.txt',
    'Phosphor Icons': 'assets/fonts/MIT-phosphor.txt',
    'Tanzil Quran Text': 'assets/legal/tanzil.txt',
  };
  for (final MapEntry(key: name, value: path) in assets.entries) {
    yield LicenseEntryWithLineBreaks([name], await rootBundle.loadString(path));
  }
}
