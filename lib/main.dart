import 'dart:async';

import 'package:adhkari/app/adhkari_app.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/sync.dart';
import 'package:adhkari/features/reminders/link_opener.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/features/widget/home_widget_sync.dart';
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
    _ => switch (kindFromWidgetUri(uri)) {
      final kind? => WirdTarget(kind),
      null => const HomeTarget(),
    },
  };

  NotificationTarget? launch;
  try {
    await reminders.initialize(onOpen: open);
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

  late final ProviderContainer container;
  final waiting = inbox.attach(
    (target) => container.read(linkOpenerProvider).open(target),
  );
  container = ProviderContainer(
    overrides: [
      launchTargetProvider.overrideWithValue(waiting ?? launch),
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
Future<void> syncInBackground() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase();
  try {
    final reminders = ReminderService();
    await reminders.initialize(onOpen: (_) {});
    await _syncAll(db, await _loadContent(), reminders);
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
