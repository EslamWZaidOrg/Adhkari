import 'dart:async';
import 'dart:io';

import 'package:adhkari/app/adhkari_app.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/compass.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/location.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/quran_search.dart';
import 'package:adhkari/core/recitation.dart';
import 'package:adhkari/core/recitation_net.dart';
import 'package:adhkari/core/recitation_store.dart';
import 'package:adhkari/features/always/always_providers.dart';
import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/prayer/city_screen.dart';
import 'package:adhkari/features/reminders/link_opener.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/reminder_ask.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/suggestions/welcome_presenter.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The content of the "dev" flavor, so tests use real texts without repeating
/// any religious text in code.
final ContentLibrary devContent = ContentLibrary.parse(
  File('assets/content/dev/adhkar.json').readAsStringSync(),
);

/// The Quran asset as tool/bundle_content.dart wrote it. Tests give it to the
/// app at once: a background isolate never answers a widget test.
final QuranText testQuran = decodeQuran(File(quranAsset).readAsStringSync());
final testQuranSearch = QuranSearch(testQuran);

final testReadings = ReadingCatalog.parse(
  File(recitationCatalogAsset).readAsStringSync(),
);

/// The answer of mp3quran.net for surah 112 of reading 5, as recorded.
final sampleTimings = File('test/fixtures/mp3quran/timing_read5_surah112.json')
    .readAsStringSync();

/// No test goes online: this answers from what it is given.
class FakeRecitations implements RecitationTransport {
  /// While true, nothing is reached.
  bool offline = false;

  /// What the times of any surah are.
  String timings = '[]';
  List<int> file = List.filled(1000, 7);
  final asked = <Uri>[];

  void _reach(Uri url) {
    asked.add(url);
    if (offline) {
      throw const RecitationException(RecitationProblem.offline);
    }
  }

  @override
  Future<Uri> resolve(Uri url) async {
    _reach(url);
    return url;
  }

  @override
  Future<int> size(Uri url) async {
    _reach(url);
    return file.length;
  }

  @override
  Future<String> text(Uri url) async {
    _reach(url);
    return timings;
  }

  @override
  Future<void> download(
    Uri url,
    File part, {
    required void Function(int received, int total) onBytes,
    required bool Function() cancelled,
  }) async {
    _reach(url);
    part.parent.createSync(recursive: true);
    part.writeAsBytesSync(file);
    onBytes(file.length, file.length);
  }
}

final testCities = CityList.parse(File('assets/cities.tsv').readAsStringSync());

final cairo = PrayerSettings.forCity(
  testCities.cities.firstWhere((c) => c.name == 'Cairo'),
);

AppDatabase memoryDatabase() {
  // Each test database is separate, so having several is fine.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
}

class FakePlatform implements PlatformBridge {
  @override
  void Function()? onVolumeKey;
  @override
  void Function()? onIncoming;

  /// What another app handed over and the app has not taken yet.
  String? incoming;

  @override
  Future<String?> takeIncomingText() async {
    final text = incoming;
    incoming = null;
    return text;
  }

  /// Where the app is said to come from.
  String? installer;

  @override
  Future<String?> installSource() async => installer;

  bool screenOn = false;

  /// Every vibration, true for the strong ones.
  final buzzes = <bool>[];

  @override
  Future<void> vibrate({required bool strong}) async => buzzes.add(strong);
  bool capturing = false;
  String? savedFile;
  String? fileToOpen;
  ({String to, String subject, String body})? email;
  String? shared;
  bool canShare = true;
  bool hasWhatsApp = true;
  ImageShare imageResult = ImageShare.opened;

  /// Every time pictures were sent.
  final images = <({List<Uint8List> pngs, String? package, String? text})>[];
  Set<String> installed = const {};
  final saved = <String>[];
  ImageSave saveResult = ImageSave.saved;

  @override
  Future<void> keepScreenOn(bool on) async => screenOn = on;
  @override
  Future<void> captureVolumeKeys(bool on) async => capturing = on;
  @override
  Future<bool> composeEmail({
    required String to,
    required String subject,
    required String body,
  }) async {
    email = (to: to, subject: subject, body: body);
    return true;
  }

  @override
  Future<bool> shareText(String text) async {
    shared = text;
    return canShare;
  }

  @override
  Future<ImageShare> shareImages(
    List<Uint8List> pngs, {
    String? package,
    String? text,
  }) async {
    images.add((pngs: pngs, package: package, text: text));
    return package != null && !hasWhatsApp
        ? ImageShare.notInstalled
        : imageResult;
  }

  @override
  Future<Set<String>> installedPackages(List<String> packages) async => {
    for (final p in packages)
      if (installed.contains(p)) p,
  };

  /// The icons that "installed" apps have, by package.
  Map<String, Uint8List> icons = const {};

  /// Every package an icon was asked for.
  final iconRequests = <String>[];

  @override
  Future<Uint8List?> appIcon(String package) async {
    iconRequests.add(package);
    return icons[package];
  }

  @override
  Future<ImageSave> saveImage(Uint8List png, String name) async {
    saved.add(name);
    return saveResult;
  }

  @override
  Future<bool> openLink(String url) async {
    links.add(url);
    // Without WhatsApp nothing on the phone knows its address.
    return hasWhatsApp || !url.startsWith('whatsapp:');
  }

  /// Every page that was opened in the browser.
  final links = <String>[];

  /// What the phone says of its battery saving.
  bool? batteryUnrestricted = true;

  @override
  Future<bool?> ignoresBatteryLimits() async => batteryUnrestricted;

  @override
  Future<bool> openBatterySettings() async => true;
  @override
  Future<bool> saveFile(String name, String content) async {
    savedFile = content;
    return true;
  }

  @override
  Future<String?> openFile() async => fileToOpen;

  /// The picture the user "chooses".
  Uint8List? picture;

  @override
  Future<Uint8List?> pickPicture() async => picture;
}

class FakeReminders extends Fake implements ReminderService {
  bool allowed = false;
  bool exact = true;
  int exactRequests = 0;
  bool grants = true;
  int requests = 0;
  int tests = 0;
  int settingsOpened = 0;

  @override
  Future<bool> isAllowed() async => allowed;
  @override
  Future<bool> isExactAllowed() async => exact;
  @override
  Future<bool> requestExact() async {
    exactRequests++;
    return exact = grants;
  }

  @override
  Future<bool> requestPermission() async {
    requests++;
    return allowed = grants;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
  @override
  Future<void> createNewsChannel(AppLocalizations l10n) async {}

  bool newsBlocked = false;

  /// The titles of the news the app showed itself.
  final news = <String>[];
  @override
  Future<bool> isNewsBlocked() async => newsBlocked;
  @override
  Future<void> showNews({
    required String id,
    required String title,
    required String body,
    required RemoteAction? action,
    required AppLocalizations l10n,
  }) async => news.add(title);
  @override
  Future<void> sendTest(AppLocalizations l10n) async => tests++;

  int laterTests = 0;

  @override
  Future<void> scheduleTest(AppLocalizations l10n) async => laterTests++;
}

/// A compass that says only what a test tells it to.
class FakeCompass {
  StreamController<CompassReading>? _readings;

  /// The city of the last listener.
  City? city;
  int started = 0;

  bool get listening => _readings?.hasListener ?? false;

  Stream<CompassReading> call(City from) {
    city = from;
    started++;
    return (_readings = StreamController<CompassReading>(sync: true)).stream;
  }

  void add(double heading, {bool low = false, bool disturbed = false}) =>
      _readings!.add(
        CompassReading(heading, lowAccuracy: low, disturbed: disturbed),
      );

  void fail() => _readings!.addError(PlatformException(code: 'no_sensor'));
}

/// A phone that is wherever a test puts it.
class FakeLocation implements LocationSource {
  /// What the next reading is, or why there is none.
  LocationFix? fix = const LocationFix(30.79, 31.0004);
  LocationFailure failure = LocationFailure.notFound;
  bool allowed = false;

  /// Every reading asked for: whether it might ask for the permission.
  final finds = <bool>[];
  int cancels = 0;
  int appSettings = 0;
  int locationSettings = 0;

  /// While set, a reading waits for it.
  Completer<void>? hold;

  @override
  Future<LocationFix> find({required bool ask}) async {
    finds.add(ask);
    await hold?.future;
    final fix = this.fix;
    if (fix == null) throw LocationException(failure);
    return fix;
  }

  @override
  Future<void> cancel() async => cancels++;
  @override
  Future<bool> permitted() async => allowed;
  @override
  Future<void> openAppSettings() async => appSettings++;
  @override
  Future<void> openLocationSettings() async => locationSettings++;
}

/// Everything around the app that a test may want to look at or replace.
class TestApp {
  TestApp({
    AppDatabase? db,
    ContentLibrary? content,
    DateTime? now,
    this.settings = const AppSettings(onboarded: true),
    this.showsUnreviewed = true,
    this.welcome = false,
    this.ask = false,
    this.always = false,
    this.launch,
    this.link,
    this.extra = const [],
  }) : db = db ?? memoryDatabase(),
       content = content ?? devContent,
       now = now ?? DateTime(2026, 3, 10, 8);

  final AppDatabase db;
  final ContentLibrary content;
  final AppSettings settings;
  final bool showsUnreviewed;

  /// Whether the welcome card may appear. Off, so that it does not surprise
  /// tests of other things.
  final bool welcome;

  /// Whether the one-time offer of reminders may appear. Off for the same
  /// reason.
  final bool ask;

  /// Whether the page of the adhan and its card may appear. Off for the same
  /// reason.
  final bool always;

  /// The notification or widget tap that started the app.
  final NotificationTarget? launch;

  /// The public link of the app, or null as long as there is none.
  final String? link;

  /// Further overrides of one test.
  final List<Override> extra;
  final platform = FakePlatform();
  final reminders = FakeReminders();
  final compass = FakeCompass();
  final location = FakeLocation();
  final recitations = FakeRecitations();

  /// Where downloads go, or null to keep nothing.
  Directory? downloadsDir;
  DateTime now;

  List<Override> get overrides => [
    databaseProvider.overrideWithValue(db),
    contentProvider.overrideWithValue(content),
    quranProvider.overrideWith((ref) => testQuran),
    quranSearchProvider.overrideWith((ref) => testQuranSearch),
    recitationCatalogProvider.overrideWith((ref) => testReadings),
    recitationTransportProvider.overrideWithValue(recitations),
    recitationStoreProvider.overrideWith(
      (ref) => RecitationStore(downloadsDir),
    ),
    showsUnreviewedProvider.overrideWithValue(showsUnreviewed),
    initialSettingsProvider.overrideWithValue(settings),
    clockProvider.overrideWithValue(() => now),
    platformProvider.overrideWithValue(platform),
    compassProvider.overrideWithValue(compass.call),
    locationProvider.overrideWithValue(location),
    cityListProvider.overrideWith((ref) => testCities),
    reminderServiceProvider.overrideWithValue(reminders),
    welcomeEnabledProvider.overrideWithValue(welcome),
    launchTargetProvider.overrideWithValue(launch),
    reminderAskEnabledProvider.overrideWithValue(ask),
    alwaysEnabledProvider.overrideWithValue(always),
    appLinkProvider.overrideWithValue(link),
    // No test reaches the real library: it is off, or brings its own.
    if (extra.isEmpty) libraryUrlProvider.overrideWithValue(null),
    ...extra,
  ];

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: overrides,
        child: const AdhkariApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Drops the whole widget tree and state, as a killed process would.
  Future<void> kill(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  }
}

void useSmallScreen(WidgetTester tester, {double textScale = 1}) {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Text is drawn as boxes in tests unless the real fonts are loaded. Call it
/// in setUpAll.
Future<void> loadAppFonts() async {
  const fonts = {
    'IBMPlexSansArabic': [
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
      'assets/fonts/IBMPlexSansArabic-Medium.ttf',
      'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
    ],
    'Amiri': ['assets/fonts/Amiri-Regular.ttf', 'assets/fonts/Amiri-Bold.ttf'],
    'AmiriQuran': ['assets/fonts/AmiriQuran-Regular.ttf'],
    'Phosphor': ['assets/fonts/Phosphor.ttf'],
    'PhosphorFill': ['assets/fonts/Phosphor-Fill.ttf'],
    'MaterialIcons': ['fonts/MaterialIcons-Regular.otf'],
  };
  for (final MapEntry(key: family, value: files) in fonts.entries) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(rootBundle.load(file));
    }
    await loader.load();
  }
}
