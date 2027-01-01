// Runs the app and walks through its main screens, for the screenshots that CI
// takes on the iPhone simulator. Never part of a release build.
//
//   flutter run -t tool/screenshot_tour.dart --flavor prod
//
// Each "TOUR <name>" line means that screen is ready to be captured.
import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/main.dart' as app;
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  await app.main();
  await _shot('01_onboarding');
  final screens = <String, String>{
    '02_home': AppRoutes.home,
    '03_session': AppRoutes.session(WirdKind.morning),
    '04_library': AppRoutes.library,
    '05_prayer': AppRoutes.prayerTab,
    '06_cities': AppRoutes.cities,
    '07_qibla': AppRoutes.qibla,
    '08_tasbih': AppRoutes.tasbih,
    '09_settings': AppRoutes.settings,
    '10_reminders': AppRoutes.reminders,
    '11_reminder_help': AppRoutes.reminderHelp,
    '12_about': AppRoutes.settingsAbout,
    '13_privacy': AppRoutes.privacy,
    '14_online_library': AppRoutes.onlineLibrary,
  };
  for (final MapEntry(key: name, value: route) in screens.entries) {
    final router = _router();
    if (router == null) {
      debugPrint('TOUR-FAILED no router');
      return;
    }
    router.go(route);
    await _shot(name);
  }
  debugPrint('TOUR done');
}

Future<void> _shot(String name) async {
  await Future<void>.delayed(const Duration(seconds: 4));
  debugPrint('TOUR $name');
  await Future<void>.delayed(const Duration(seconds: 5));
}

GoRouter? _router() {
  GoRouter? found;
  void visit(Element element) {
    if (found != null) return;
    found = GoRouter.maybeOf(element);
    if (found == null) element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return found;
}
