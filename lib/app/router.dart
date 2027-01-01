import 'package:adhkari/features/always/always_screen.dart';
import 'package:adhkari/app/app_shell.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_screen.dart';
import 'package:adhkari/features/home/home_screen.dart';
import 'package:adhkari/features/khatma/family_screen.dart';
import 'package:adhkari/features/khatma/khatma_done_screen.dart';
import 'package:adhkari/features/khatma/khatma_received_screen.dart';
import 'package:adhkari/features/khatma/khatma_screen.dart';
import 'package:adhkari/features/khatma/khatma_start_screen.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/inbox/inbox_screen.dart';
import 'package:adhkari/features/library/saved_screen.dart';
import 'package:adhkari/features/listen/downloads_screen.dart';
import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/features/listen/listen_screen.dart';
import 'package:adhkari/features/listen/mini_player.dart';
import 'package:adhkari/features/listen/reciter_credits_screen.dart';
import 'package:adhkari/features/listen/reciters_screen.dart';
import 'package:adhkari/features/memorize/memorize_dhikr_screen.dart';
import 'package:adhkari/features/memorize/memorize_test_screen.dart';
import 'package:adhkari/features/memorize/memorize_verses_screen.dart';
import 'package:adhkari/features/my_wird/add_adhkar_screen.dart';
import 'package:adhkari/features/my_wird/incoming_wird.dart';
import 'package:adhkari/features/my_wird/my_wird_screen.dart';
import 'package:adhkari/features/my_wird/received_wird_screen.dart';
import 'package:adhkari/features/onboarding/onboarding_screen.dart';
import 'package:adhkari/features/online_library/library_item_screen.dart';
import 'package:adhkari/features/online_library/online_library_screen.dart';
import 'package:adhkari/features/online_library/submit_screen.dart';
import 'package:adhkari/features/prayer/city_screen.dart';
import 'package:adhkari/features/prayer/month_screen.dart';
import 'package:adhkari/features/prayer/prayer_times_screen.dart';
import 'package:adhkari/features/prayer_guide/prayer_guide_screen.dart';
import 'package:adhkari/features/progress/progress_screen.dart';
import 'package:adhkari/features/qibla/qibla_screen.dart';
import 'package:adhkari/features/quran/quran_home_screen.dart';
import 'package:adhkari/features/quran/quran_marks_screen.dart';
import 'package:adhkari/features/quran/quran_reminders_screen.dart';
import 'package:adhkari/features/quran/quran_reader_screen.dart';
import 'package:adhkari/features/reminders/adhan_screen.dart';
import 'package:adhkari/features/reminders/reminder_help_screen.dart';
import 'package:adhkari/features/reminders/reminders_screen.dart';
import 'package:adhkari/features/reminders/voice/voice_screen.dart';
import 'package:adhkari/features/remote/feature_gate.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/session/session_screen.dart';
import 'package:adhkari/features/settings/about_screens.dart';
import 'package:adhkari/features/settings/settings_pages.dart';
import 'package:adhkari/features/settings/settings_screen.dart';
import 'package:adhkari/features/tasbih/tasbih_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AppRoutes {
  static const home = '/';
  static const library = '/library';

  /// The favorites and, on [memorize], what is being memorized.
  static const saved = '/saved';
  static const memorize = '/memorize';

  /// The Quran tab, and the reader opened at a verse.
  static const quran = '/quran';
  static const quranMarks = '/quran-marks';
  static const quranReminders = '/quran-reminders';

  /// With [visit], the verse is only looked up: see QuranReaderScreen.visit.
  static String quranRead(VerseRef ref, {bool visit = false}) =>
      '$quran/read/${ref.surah}?ayah=${ref.ayah}${visit ? '&visit=1' : ''}';

  static const listen = '/listen';
  static const listenReciters = '/listen/reciters';
  static const listenDownloads = '/listen/downloads';
  static const khatma = '/khatma';
  static const khatmaNew = '/khatma/new';
  static const khatmaFamily = '/khatma/family';
  static const khatmaReceived = '/khatma-received';
  static String khatmaEdit(int id) => '$khatmaNew?edit=$id';
  static String khatmaDone(int id) => '$khatma/done/$id';
  static String khatmaFamilyOf(String id) => '$khatmaFamily/$id';

  /// The prayer tab. [prayerTimes] is the same screen pushed over another one.
  static const prayerTab = '/prayer';
  static const tasbih = '/tasbih';
  static const settings = '/settings';
  static const settingsReading = '/settings/reading';
  static const settingsAppearance = '/settings/appearance';
  static const settingsCounting = '/settings/counting';
  static const settingsReminders = '/settings/reminders';
  static const settingsDay = '/settings/day';
  static const settingsAbout = '/settings/about';
  static const reminders = '/reminders';
  static const reminderHelp = '/reminder-help';
  static const prayerTimes = '/prayer-times';

  /// What there is to know about one prayer.
  static String prayerGuide(PrayerTime prayer) =>
      '/prayer-guide/${prayer.name}';
  static const adhan = '/adhan';
  static const voiceDhikr = '/voice-dhikr';
  static const always = '/always';
  static const cities = '/cities';
  static const qibla = '/qibla';
  static const prayerMonth = '/prayer-month';
  static const progress = '/progress';
  static const inbox = '/inbox';
  static const sources = '/sources';
  static const reciterPictures = '/reciter-pictures';
  static const privacy = '/privacy';
  static const onboarding = '/welcome';
  static const myWird = '/my-wird';
  static const myWirdAdd = '/my-wird/add';

  /// The library of the server; [library] is the adhkar of the app.
  static const onlineLibrary = '/online-library';
  static String onlineItem(String id) => '$onlineLibrary/$id';
  static const onlineAdd = '$onlineLibrary/add';
  static const wirdReceived = '/wird-received';

  /// With [at], the reading of the user's wird opens at that dhikr.
  static String myWirdReading({String? at}) =>
      '/my-wird/read'
      '${at == null ? '' : '?at=${Uri.encodeQueryComponent(at)}'}';

  /// With [at], the reading opens at that dhikr of the wird.
  static String session(WirdKind kind, {String? at}) =>
      '/session/${kind.category}'
      '${at == null ? '' : '?at=${Uri.encodeQueryComponent(at)}'}';
  static String wird(WirdKind kind) => '/wird/${kind.category}';
  static String chapter(Chapter chapter) => '/chapter/${chapter.name}';

  /// With a [chapter], the screen also leads to the dhikr before and after.
  static String dhikr(String id, {Chapter? chapter}) =>
      '/dhikr/$id${chapter == null ? '' : '?in=${chapter.name}'}';
  static String memorizeDhikr(String id) => '/memorize-dhikr/$id';
  static String memorizeVerses(int surah, int from, int to) =>
      '/memorize-verses/$surah?from=$from&to=$to';
  static String memorizeTest(int surah, int from, int to) =>
      '/memorize-test/$surah?from=$from&to=$to';
}

/// The navigators that a welcome card has to know about: the one of the whole
/// app and the one of the home tab, which holds what is pushed above that tab.
final navigatorKeysProvider = Provider(
  (ref) =>
      (root: GlobalKey<NavigatorState>(), home: GlobalKey<NavigatorState>()),
);

final routerProvider = Provider<GoRouter>((ref) {
  final content = ref.watch(contentProvider);

  /// Links can come from an old widget or notification, so a wird or dhikr
  /// that does not exist leads home.
  String? needsWird(BuildContext _, GoRouterState state) {
    final kind = WirdKind.fromCategory(state.pathParameters['kind']);
    return kind != null && content.has(kind) ? null : AppRoutes.home;
  }

  String? needsChapter(BuildContext _, GoRouterState state) {
    final chapter = Chapter.fromCategory(state.pathParameters['name']);
    return chapter != null && content.inChapter(chapter).isNotEmpty
        ? null
        : AppRoutes.home;
  }

  String? needsDhikr(BuildContext _, GoRouterState state) =>
      content.byId(state.pathParameters['id']!) == null ? AppRoutes.home : null;

  // With no server there is no library, whatever link asks for it.
  String? needsLibrary(BuildContext context, GoRouterState _) =>
      ProviderScope.containerOf(context).read(libraryBaseProvider) == null
      ? AppRoutes.home
      : null;

  String? needsListening(BuildContext context, GoRouterState _) =>
      ProviderScope.containerOf(context).read(recitationsEnabledProvider)
      ? null
      : AppRoutes.quran;

  WirdKind kindOf(GoRouterState state) =>
      WirdKind.fromCategory(state.pathParameters['kind'])!;
  Dhikr dhikrOf(GoRouterState state) =>
      content.byId(state.pathParameters['id']!)!;

  final keys = ref.watch(navigatorKeysProvider);
  final router = GoRouter(
    navigatorKey: keys.root,
    initialLocation: ref.read(settingsProvider).onboarded
        ? AppRoutes.home
        : AppRoutes.onboarding,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          _branch(AppRoutes.home, const HomeScreen(), key: keys.home),
          _branch(
            AppRoutes.quran,
            const WithMiniPlayer(child: QuranHomeScreen()),
          ),
          _branch(AppRoutes.library, const LibraryScreen()),
          _branch(AppRoutes.prayerTab, const PrayerTimesScreen(tab: true)),
          _branch(AppRoutes.tasbih, const TasbihScreen()),
        ],
      ),
      _page(AppRoutes.saved, (_) => const SavedScreen()),
      _page(
        '${AppRoutes.quran}/read/:surah',
        (state) => WithMiniPlayer(
          child: QuranReaderScreen(
            // Another place is another reader.
            key: ValueKey(state.uri.toString()),
            surah: int.parse(state.pathParameters['surah']!),
            ayah: int.tryParse(state.uri.queryParameters['ayah'] ?? '') ?? 1,
            visit: state.uri.queryParameters['visit'] == '1',
          ),
        ),
        redirect: (_, state) =>
            switch (int.tryParse(state.pathParameters['surah']!)) {
              final n? when n >= 1 && n <= surahCount => null,
              _ => AppRoutes.quran,
            },
      ),
      _page(
        AppRoutes.listen,
        (_) =>
            const FeatureGate(RemoteFeature.recitations, child: ListenScreen()),
        redirect: needsListening,
      ),
      _page(
        AppRoutes.listenReciters,
        (_) => const FeatureGate(
          RemoteFeature.recitations,
          child: RecitersScreen(),
        ),
        redirect: needsListening,
      ),
      _page(
        AppRoutes.listenDownloads,
        (_) => const FeatureGate(
          RemoteFeature.recitations,
          child: DownloadsScreen(),
        ),
        redirect: needsListening,
      ),
      _page(AppRoutes.quranMarks, (_) => const QuranMarksScreen()),
      _page(AppRoutes.quranReminders, (_) => const QuranRemindersScreen()),
      _page(AppRoutes.khatma, (_) => const KhatmaScreen()),
      _page(
        AppRoutes.khatmaNew,
        (state) => KhatmaStartScreen(
          editId: int.tryParse(state.uri.queryParameters['edit'] ?? ''),
        ),
      ),
      _page(
        '${AppRoutes.khatma}/done/:id',
        (state) =>
            KhatmaDoneScreen(int.tryParse(state.pathParameters['id']!) ?? 0),
      ),
      _page(AppRoutes.khatmaFamily, (_) => const FamilyKhatmaScreen()),
      _page(
        '${AppRoutes.khatmaFamily}/:id',
        (state) => FamilyDetailScreen(state.pathParameters['id']!),
      ),
      _page(
        AppRoutes.khatmaReceived,
        (_) => const KhatmaReceivedScreen(),
        redirect: (context, _) =>
            ProviderScope.containerOf(context).read(receivedKhatmaProvider) ==
                null
            ? AppRoutes.home
            : null,
      ),
      _page(AppRoutes.memorize, (_) => const SavedScreen(memorize: true)),
      _page(AppRoutes.myWird, (_) => const MyWirdScreen()),
      _page(AppRoutes.myWirdAdd, (_) => const AddAdhkarScreen()),
      _page(
        '/my-wird/read',
        (state) => MyWirdReadingScreen(at: state.uri.queryParameters['at']),
      ),
      _page(
        AppRoutes.wirdReceived,
        (_) => const ReceivedWirdScreen(),
        redirect: (context, _) =>
            ProviderScope.containerOf(context).read(receivedWirdProvider) ==
                null
            ? AppRoutes.home
            : null,
      ),
      _page(
        AppRoutes.onlineLibrary,
        (_) => const FeatureGate(
          RemoteFeature.library,
          child: OnlineLibraryScreen(),
        ),
        redirect: needsLibrary,
      ),
      // Before ":id", which would take it for an item.
      _page(
        AppRoutes.onlineAdd,
        (_) => const FeatureGate(
          RemoteFeature.library,
          child: FeatureGate(RemoteFeature.submissions, child: SubmitScreen()),
        ),
        redirect: needsLibrary,
      ),
      _page(
        '${AppRoutes.onlineLibrary}/:id',
        (state) => FeatureGate(
          RemoteFeature.library,
          child: LibraryItemScreen(
            state.pathParameters['id']!,
            known: switch (state.extra) {
              final LibraryItem item => item,
              _ => null,
            },
          ),
        ),
        redirect: needsLibrary,
      ),
      _page(AppRoutes.onboarding, (_) => const OnboardingScreen()),
      _page(AppRoutes.settings, (_) => const SettingsScreen()),
      _page(AppRoutes.settingsReading, (_) => const ReadingSettingsScreen()),
      _page(
        AppRoutes.settingsAppearance,
        (_) => const AppearanceSettingsScreen(),
      ),
      _page(AppRoutes.settingsCounting, (_) => const CountingSettingsScreen()),
      _page(AppRoutes.settingsReminders, (_) => const ReminderSettingsScreen()),
      _page(AppRoutes.settingsDay, (_) => const DaySettingsScreen()),
      _page(AppRoutes.settingsAbout, (_) => const AboutSettingsScreen()),
      _page(AppRoutes.reminders, (_) => const RemindersScreen()),
      _page(AppRoutes.reminderHelp, (_) => const ReminderHelpScreen()),
      _page(AppRoutes.prayerTimes, (_) => const PrayerTimesScreen()),
      _page(AppRoutes.adhan, (_) => const AdhanScreen()),
      _page(AppRoutes.always, (_) => const AlwaysScreen()),
      _page(AppRoutes.voiceDhikr, (_) => const VoiceScreen()),
      _page(
        '/prayer-guide/:prayer',
        (state) => PrayerGuideScreen(
          PrayerTime.values.byName(state.pathParameters['prayer']!),
        ),
        // Sunrise is not a prayer.
        redirect: (_, state) =>
            PrayerTime.values.any(
              (p) =>
                  p != PrayerTime.sunrise &&
                  p.name == state.pathParameters['prayer'],
            )
            ? null
            : AppRoutes.prayerTimes,
      ),
      _page(AppRoutes.cities, (_) => const CityScreen()),
      _page(AppRoutes.qibla, (_) => const QiblaScreen()),
      _page(AppRoutes.prayerMonth, (_) => const PrayerMonthScreen()),
      _page(AppRoutes.progress, (_) => const ProgressScreen()),
      _page(AppRoutes.inbox, (_) => const InboxScreen()),
      _page(AppRoutes.sources, (_) => const SourcesScreen()),
      _page(AppRoutes.reciterPictures, (_) => const ReciterCreditsScreen()),
      _page(AppRoutes.privacy, (_) => const PrivacyScreen()),
      _page('/session/:kind', (state) {
        final kind = kindOf(state);
        final at = state.uri.queryParameters['at'];
        return SessionScreen(
          kind,
          at: content.of(kind).any((d) => d.id == at) ? at : null,
        );
      }, redirect: needsWird),
      _page(
        '/wird/:kind',
        (state) => WirdListScreen(kindOf(state)),
        redirect: needsWird,
      ),
      _page(
        '/chapter/:name',
        (state) =>
            ChapterScreen(Chapter.fromCategory(state.pathParameters['name'])!),
        redirect: needsChapter,
      ),
      _page(
        '/dhikr/:id',
        (state) => DhikrScreen(
          dhikrOf(state),
          chapter: Chapter.fromCategory(state.uri.queryParameters['in']),
        ),
        redirect: needsDhikr,
      ),
      _page(
        '/memorize-dhikr/:id',
        (state) => MemorizeDhikrScreen(dhikrOf(state)),
        redirect: needsDhikr,
      ),
      _page(
        '/memorize-test/:surah',
        (state) => MemorizeTestScreen(
          key: ValueKey(state.uri.toString()),
          surah: int.parse(state.pathParameters['surah']!),
          from: int.tryParse(state.uri.queryParameters['from'] ?? '') ?? 1,
          to: int.tryParse(state.uri.queryParameters['to'] ?? '') ?? 1,
        ),
        redirect: (_, state) =>
            switch (int.tryParse(state.pathParameters['surah']!)) {
              final n? when n >= 1 && n <= surahCount => null,
              _ => AppRoutes.memorize,
            },
      ),
      _page(
        '/memorize-verses/:surah',
        (state) => WithMiniPlayer(
          child: MemorizeVersesScreen(
            // Another passage is another screen.
            key: ValueKey(state.uri.toString()),
            surah: int.parse(state.pathParameters['surah']!),
            from: int.tryParse(state.uri.queryParameters['from'] ?? '') ?? 1,
            to: int.tryParse(state.uri.queryParameters['to'] ?? '') ?? 1,
          ),
        ),
        redirect: (_, state) =>
            switch (int.tryParse(state.pathParameters['surah']!)) {
              final n? when n >= 1 && n <= surahCount => null,
              _ => AppRoutes.memorize,
            },
      ),
    ],
    errorBuilder: (context, state) => const HomeScreen(),
  );
  ref.onDispose(router.dispose);
  return router;
});

StatefulShellBranch _branch(
  String path,
  Widget screen, {
  GlobalKey<NavigatorState>? key,
}) => StatefulShellBranch(
  navigatorKey: key,
  routes: [GoRoute(path: path, builder: (context, state) => screen)],
);

GoRoute _page(
  String path,
  Widget Function(GoRouterState) build, {
  GoRouterRedirect? redirect,
}) => GoRoute(
  path: path,
  redirect: redirect,
  pageBuilder: (context, state) => _fadePage(context, state, build(state)),
);

Page<void> _fadePage(BuildContext context, GoRouterState state, Widget child) {
  final duration = MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : AppMotion.standard;
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(opacity: animation, child: child),
    child: child,
  );
}
