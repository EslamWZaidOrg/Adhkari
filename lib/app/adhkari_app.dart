import 'dart:async';
import 'dart:math';

import 'package:adhkari/features/always/always_providers.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/theme.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/quran_follow.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/sync.dart';
import 'package:adhkari/features/khatma/khatma_providers.dart';
import 'package:adhkari/features/listen/recitation_controller.dart';
import 'package:adhkari/features/my_wird/incoming_wird.dart';
import 'package:adhkari/features/online_library/library_repository.dart';
import 'package:adhkari/features/prayer/locate.dart';
import 'package:adhkari/features/push/push_providers.dart';
import 'package:adhkari/features/push/push_sync.dart';
import 'package:adhkari/features/reminders/link_opener.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/on_time.dart';
import 'package:adhkari/features/reminders/reminder_ask.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/remote/news_refresh.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/features/stats/app_source.dart';
import 'package:adhkari/features/stats/usage_counts.dart';
import 'package:adhkari/features/suggestions/welcome_presenter.dart';
import 'package:adhkari/features/suggestions/welcome_rules.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class AdhkariApp extends ConsumerStatefulWidget {
  const AdhkariApp({super.key});

  @override
  ConsumerState<AdhkariApp> createState() => _AdhkariAppState();
}

class _AdhkariAppState extends ConsumerState<AdhkariApp> {
  late final AppLifecycleListener _lifecycle;

  /// When the app left the screen.
  DateTime? _hiddenAt;

  /// Tries the push service again while the app is open.
  Timer? _pushAgain;
  var _pushTries = 0;
  var _pushing = false;
  var _pushMore = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.read(nowProvider.notifier).refresh();
        // The user may come back from the system settings.
        ref
          ..invalidate(notificationsAllowedProvider)
          ..invalidate(exactAlarmsAllowedProvider);
        _sync();
        _relocate();
        _count();
        _news();
        // Also what is still owed to the push service.
        unawaited(_push());
        final hiddenAt = _hiddenAt;
        _hiddenAt = null;
        if (hiddenAt != null &&
            ref.read(clockProvider)().difference(hiddenAt) >= reopenAfter) {
          _welcome();
        }
      },
      // Leaves fresh progress on the home screen widget.
      onHide: () {
        _pushAgain?.cancel();
        _hiddenAt ??= ref.read(clockProvider)();
        _sync();
      },
    );
    // The reminder and the widget follow the khatma, however it changes: by
    // reading, by hand, or by a new plan.
    ref.listenManual(khatmasProvider, (before, after) {
      if (before?.value != null && after.value != null) _sync();
    });
    // The reader follows the recitation.
    ref.listenManual(
      playingVerseProvider,
      (_, verse) => ref.read(followedVerseProvider.notifier).follow(verse),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sync();
      _relocate();
      _count();
      _news();
      unawaited(_push());
      unawaited(_start());
    });
  }

  Future<void> _start() async {
    final target = ref.read(launchTargetProvider);
    // Opened by a notification or the widget: show what it leads to.
    if (target != null) ref.read(linkOpenerProvider).open(target);
    // A wird that another app handed over comes first of all else.
    final received = await ref.read(wirdInboxProvider).start();
    if (mounted && target == null && !received) _welcome();
  }

  /// What the owner says and publishes. Never waited for.
  void _news() => unawaited(refreshNews(ref));

  /// Push follows the news switch and the permission: with both, its topics;
  /// without, no number at all.
  Future<void> _push() async {
    // One at a time: what is asked for meanwhile is done right after.
    if (_pushing) {
      _pushMore = true;
      return;
    }
    _pushing = true;
    var done = false;
    try {
      do {
        _pushMore = false;
        done = await _pushOnce();
      } while (_pushMore && mounted);
    } finally {
      _pushing = false;
    }
    if (!mounted) return;
    ref.invalidate(newsStateProvider);
    _pushAgain?.cancel();
    if (done) {
      _pushTries = 0;
    } else {
      _pushAgain = Timer(
        pushRetryAfter(_pushTries++),
        () => unawaited(_push()),
      );
    }
  }

  Future<bool> _pushOnce() {
    _pushAgain?.cancel();
    return syncPushNow(
      ref,
      onOpen: (action) {
        if (!mounted) return;
        ref
            .read(linkOpenerProvider)
            .open(NotificationTarget.parse('message:$action')!);
      },
      onForeground: (message) {
        if (!mounted) return;
        unawaited(refreshNews(ref, force: true));
        unawaited(showPushed(ref, message));
      },
    );
  }

  /// The offer of reminders, when it is due, goes first and holds the welcome
  /// card back for this time.
  void _welcome() {
    final ask = ref.read(reminderAskProvider);
    final welcome = ref.read(welcomePresenterProvider);
    final opener = ref.read(soundSetupOpenerProvider);
    unawaited(() async {
      // One thing at a time: the page of the adhan comes before the offer.
      final asked = opener.maybeOpen() || await ask.maybeShow();
      if (mounted) await welcome.enter(card: !asked);
    }());
  }

  @override
  void dispose() {
    _pushAgain?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  /// Only reads an automatic location that is old; it never asks.
  void _relocate() => unawaited(ref.read(locatorProvider).refreshQuietly());

  void _sync() => unawaited(ref.read(syncProvider)());

  /// The anonymous totals. Never waited for, and nothing is shown of it.
  void _count() {
    final transport = ref.read(libraryTransportProvider);
    final base = ref.read(libraryBaseProvider);
    if (transport == null || base == null) return;
    unawaited(
      sendCounts(
        ref.read(databaseProvider),
        transport,
        base,
        opened: ref.read(todayProvider),
        source: () => readAppSource(ref.read(platformProvider)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final seniorMode = ref.watch(settingsProvider.select((s) => s.seniorMode));
    ref
      ..listen(
        settingsProvider.select(
          (s) => (s.instantNews, s.libraryNews, s.muted, s.language),
        ),
        (_, _) => unawaited(_push()),
      )
      ..listen(pushRetryProvider, (_, _) => unawaited(_push()))
      ..listen(
        remoteAppProvider.select((s) => scheduleMark(s.app)),
        (_, _) => _sync(),
      )
      ..listen(notificationsAllowedProvider.select((a) => a.value), (_, _) {
        unawaited(_push());
      });
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      locale: ref.watch(settingsProvider.select((s) => s.language.locale)),
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildAppTheme(Brightness.light, largeControls: seniorMode),
      darkTheme: buildAppTheme(Brightness.dark, largeControls: seniorMode),
      themeMode: ref.watch(settingsProvider.select((s) => s.themeMode)),
      routerConfig: ref.watch(routerProvider),
      // The region covers the screens that have no app bar.
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemOverlayStyle(Theme.of(context).brightness),
        child: seniorMode ? _LargerText(child: child!) : child!,
      ),
    );
  }
}

/// Senior mode enlarges the interface text on top of the system setting.
class _LargerText extends StatelessWidget {
  const _LargerText({required this.child});

  static const _factor = 1.2;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final system = MediaQuery.textScalerOf(context).scale(16) / 16;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(max(system, min(system * _factor, 2))),
      ),
      child: child,
    );
  }
}
