import 'dart:async';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/link_opener.dart';
import 'package:adhkari/features/suggestions/suggestion_controller.dart';
import 'package:adhkari/features/suggestions/welcome_dialog.dart';
import 'package:adhkari/features/suggestions/welcome_rules.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// False in widget tests that are about something else.
final welcomeEnabledProvider = Provider<bool>((ref) => true);

/// The day the card was last shown, for "once a day".
const welcomeDayKey = 'welcome_day';

final welcomePresenterProvider = Provider<WelcomePresenter>(
  WelcomePresenter.new,
);

class WelcomePresenter {
  WelcomePresenter(this._ref);

  final Ref _ref;
  Route<void>? _route;

  /// Moves to a new suggestion for this opening of the app, and shows it in
  /// the welcome card when the rules allow and [card] is not held back.
  Future<void> enter({bool card = true}) async {
    if (!_ref.read(welcomeEnabledProvider)) return;
    final opener = _ref.read(linkOpenerProvider);
    if (opener.openedJustNow) return;
    if (!_ref.read(settingsProvider).onboarded) return;
    final dhikr = await _ref.read(suggestionProvider.notifier).enter();
    if (dhikr == null || !card) return;
    final db = _ref.read(databaseProvider);
    final lastShown = await db.readValue(welcomeDayKey);
    final settings = _ref.read(settingsProvider);
    final today = settings.dayKeyAt(_ref.read(clockProvider)());
    final keys = _ref.read(navigatorKeysProvider);
    final navigator = keys.root.currentState;
    if (navigator == null ||
        _route != null ||
        !shouldShowWelcome(
          mode: settings.welcome,
          onboarded: settings.onboarded,
          openedFromLink: opener.openedJustNow,
          homeOnTop: homeIsOnTop(_ref),
          today: today,
          lastShownDay: lastShown,
        )) {
      return;
    }
    final context = navigator.context;
    if (!context.mounted) return;
    final still = MediaQuery.disableAnimationsOf(context);
    final route = RawDialogRoute<void>(
      barrierDismissible: true,
      barrierColor: const Color(0xB3000000),
      barrierLabel: AppLocalizations.of(context).close,
      transitionDuration: still ? Duration.zero : AppMotion.slow,
      transitionBuilder: (context, animation, secondary, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: AppMotion.curve,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
      pageBuilder: (context, animation, secondary) => const WelcomeDialog(),
    );
    _route = route;
    unawaited(navigator.push(route).whenComplete(() => _route = null));
    await db.writeValue(welcomeDayKey, today);
  }

  /// Takes the card away, for example when a notification is tapped.
  void dismiss() {
    final route = _route;
    _route = null;
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
  }
}

/// Whether the home tab is what the user sees, with nothing above it.
bool homeIsOnTop(Ref ref) {
  final router = ref.read(routerProvider);
  if (router.routerDelegate.currentConfiguration.uri.path != AppRoutes.home) {
    return false;
  }
  final keys = ref.read(navigatorKeysProvider);
  bool nothingAbove(NavigatorState? navigator) {
    var first = true;
    // Looks at the top route without popping anything.
    navigator?.popUntil((route) {
      first = route.isFirst;
      return true;
    });
    return first;
  }

  return nothingAbove(keys.root.currentState) &&
      nothingAbove(keys.home.currentState);
}
