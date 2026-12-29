import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_screen.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/home/home_screen.dart';
import 'package:adhkari/features/reminders/link_opener.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/reminders_screen.dart';
import 'package:adhkari/features/session/session_screen.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/features/share_today/share_today_card.dart';
import 'package:adhkari/features/suggestions/suggestion_labels.dart';
import 'package:adhkari/features/suggestions/suggestion_pool.dart';
import 'package:adhkari/features/suggestions/welcome_dialog.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

final _l10n = lookupAppLocalizations(const Locale('ar'));

final _dialog = find.byType(WelcomeDialog);

String _shown(WidgetTester tester) => tester
    .widget<DhikrText>(
      find.descendant(of: _dialog, matching: find.byType(DhikrText)),
    )
    .dhikr
    .id;

/// The record of the card on the home screen.
String _card(WidgetTester tester) =>
    tester.widget<SharePreview>(find.byType(SharePreview)).dhikr.id;

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first));

/// Leaves the app for [away] and comes back.
Future<void> _leave(WidgetTester tester, TestApp app, Duration away) async {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  app.now = app.now.add(away);
  for (final state in [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pumpAndSettle();
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _done(WidgetTester tester) async {
  await tester.tap(find.text(_l10n.done));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('greets a cold start with the text of the day and closes', (
    tester,
  ) async {
    final app = TestApp(welcome: true);
    await app.pump(tester);
    expect(_dialog, findsOneWidget);
    final first = _shown(tester);
    expect(
      find.descendant(
        of: _dialog,
        matching: find.text(_l10n.kindName(devContent.byId(first)!)),
      ),
      findsOneWidget,
    );
    await _done(tester);
    expect(_dialog, findsNothing);
    // The home card shows the same text.
    _tall(tester);
    await tester.pumpAndSettle();
    expect(_card(tester), first);

    // The same all day, and another the next day.
    await app.kill(tester);
    await app.pump(tester);
    expect(_shown(tester), first);
    await app.kill(tester);
    app.now = app.now.add(const Duration(days: 1));
    await app.pump(tester);
    expect(_shown(tester), isNot(first));
  });

  testWidgets('closes with back and with a tap outside', (tester) async {
    final app = TestApp(welcome: true);
    await app.pump(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_dialog, findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);

    await app.kill(tester);
    await app.pump(tester);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(_dialog, findsNothing);
  });

  testWidgets('another one, the star and the share sheet', (tester) async {
    final app = TestApp(welcome: true);
    await app.pump(tester);
    final first = _shown(tester);
    await tester.tap(find.text(_l10n.anotherOne));
    await tester.pumpAndSettle();
    final second = _shown(tester);
    expect(second, isNot(first));
    await tester.tap(find.byTooltip(_l10n.addFavorite));
    await tester.pumpAndSettle();
    final saved = await app.db.select(app.db.favorites).get();
    expect([for (final f in saved) f.dhikrId], [second]);
    await tester.tap(
      find.descendant(of: _dialog, matching: find.byTooltip(_l10n.share)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ShareSheet), findsOneWidget);
  });

  testWidgets('can be switched off from the card itself', (tester) async {
    final app = TestApp(welcome: true);
    await app.pump(tester);
    await tester.tap(find.byTooltip(_l10n.welcomeSettings));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.welcomeOff));
    await tester.pumpAndSettle();
    expect((await AppSettings.load(app.db)).welcome, WelcomeMode.off);
  });

  testWidgets('does not appear when switched off', (tester) async {
    await TestApp(
      welcome: true,
      settings: const AppSettings(onboarded: true, welcome: WelcomeMode.off),
    ).pump(tester);
    expect(_dialog, findsNothing);
  });

  testWidgets('once a day means once a day', (tester) async {
    final app = TestApp(
      welcome: true,
      settings: const AppSettings(onboarded: true, welcome: WelcomeMode.daily),
    );
    await app.pump(tester);
    expect(_dialog, findsOneWidget);
    await app.kill(tester);
    await app.pump(tester);
    expect(_dialog, findsNothing);
    await app.kill(tester);
    app.now = app.now.add(const Duration(days: 1));
    await app.pump(tester);
    expect(_dialog, findsOneWidget);
  });

  testWidgets('stays away during and right after the first run', (
    tester,
  ) async {
    final app = TestApp(welcome: true, settings: const AppSettings());
    await app.pump(tester);
    expect(_dialog, findsNothing);
    await tester.tap(find.text(_l10n.skipIntro));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(_dialog, findsNothing);
  });

  testWidgets('comes back only after half an hour away', (tester) async {
    final app = TestApp(welcome: true);
    await app.pump(tester);
    await _done(tester);
    await _leave(tester, app, const Duration(minutes: 29));
    expect(_dialog, findsNothing);
    await _leave(tester, app, const Duration(minutes: 30));
    expect(_dialog, findsOneWidget);
    // A second one is never put on top of the first.
    await _leave(tester, app, const Duration(hours: 1));
    expect(_dialog, findsOneWidget);
  });

  testWidgets('never covers another screen or a sheet', (tester) async {
    final app = TestApp(welcome: true);
    await app.pump(tester);
    await _done(tester);
    await tester.tap(find.byTooltip(_l10n.settings));
    await tester.pumpAndSettle();
    await _leave(tester, app, const Duration(hours: 1));
    expect(_dialog, findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(_dialog, findsNothing);
    // Another tab, then a sheet of the home tab.
    await tester.tap(
      find.widgetWithText(NavigationDestination, _l10n.tabTasbih),
    );
    await tester.pumpAndSettle();
    await _leave(tester, app, const Duration(hours: 1));
    expect(_dialog, findsNothing);
    await tester.tap(find.widgetWithText(NavigationDestination, _l10n.tabHome));
    await tester.pumpAndSettle();
    showModalBottomSheet<void>(
      context: tester.element(find.byType(HomeScreen)),
      builder: (context) => const SizedBox(height: 100),
    ).ignore();
    await tester.pumpAndSettle();
    await _leave(tester, app, const Duration(hours: 1));
    expect(_dialog, findsNothing);
  });

  testWidgets('a cold start from a notification goes to its dhikr', (
    tester,
  ) async {
    final id = suggestionPool(devContent).last.id;
    await TestApp(welcome: true, launch: DhikrTarget(id)).pump(tester);
    expect(_dialog, findsNothing);
    expect(tester.widget<DhikrScreen>(find.byType(DhikrScreen)).dhikr.id, id);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(_dialog, findsNothing);
  });

  testWidgets('a cold start from a wird or the widget shows no card', (
    tester,
  ) async {
    await TestApp(
      welcome: true,
      launch: const WirdTarget(WirdKind.morning),
    ).pump(tester);
    expect(find.byType(SessionScreen), findsOneWidget);
    expect(_dialog, findsNothing);
  });

  testWidgets('the share action opens the sheet on the dhikr', (tester) async {
    final id = suggestionPool(devContent).first.id;
    await TestApp(launch: DhikrTarget(id, share: true)).pump(tester);
    expect(find.byType(ShareSheet), findsOneWidget);
    expect(find.byType(DhikrScreen, skipOffstage: false), findsOneWidget);
  });

  testWidgets('a tap while running replaces the card', (tester) async {
    final app = TestApp(welcome: true);
    await app.pump(tester);
    expect(_dialog, findsOneWidget);
    final id = suggestionPool(devContent).last.id;
    _container(tester).read(linkOpenerProvider).open(DhikrTarget(id));
    await tester.pumpAndSettle();
    expect(_dialog, findsNothing);
    expect(find.byType(DhikrScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(_dialog, findsNothing);
  });

  testWidgets('a tap that brings the app back shows no card', (tester) async {
    final app = TestApp(welcome: true);
    await app.pump(tester);
    await _done(tester);
    app.now = app.now.add(const Duration(hours: 1));
    _container(tester).read(linkOpenerProvider).open(const HomeTarget());
    await _leave(tester, app, Duration.zero);
    expect(_dialog, findsNothing);
  });

  testWidgets('an unknown dhikr or chapter opens home', (tester) async {
    await TestApp().pump(tester);
    final opener = _container(tester).read(linkOpenerProvider);
    opener.open(const DhikrTarget('gone'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(DhikrScreen), findsNothing);
    _container(tester).read(routerProvider).push(AppRoutes.settings).ignore();
    await tester.pumpAndSettle();
    opener.open(const HomeTarget());
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('the home card changes on request and offers the notifications', (
    tester,
  ) async {
    _tall(tester);
    final app = TestApp();
    await app.pump(tester);
    final first = _card(tester);
    await tester.tap(find.text(_l10n.dailyAnother));
    await tester.pumpAndSettle();
    expect(_card(tester), isNot(first));

    await tester.tap(find.text(_l10n.offerNudges));
    await tester.pumpAndSettle();
    expect(find.byType(RemindersScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.offerNudges), findsNothing);
    expect((await AppSettings.load(app.db)).nudgeOfferDone, isTrue);
  });

  testWidgets('the offer can be hidden', (tester) async {
    _tall(tester);
    final app = TestApp();
    await app.pump(tester);
    await tester.tap(find.byTooltip(_l10n.offerDismiss));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.offerNudges), findsNothing);
    expect((await AppSettings.load(app.db)).nudges.enabled, isFalse);
  });

  testWidgets('senior mode has fewer actions', (tester) async {
    await TestApp(
      welcome: true,
      settings: const AppSettings(onboarded: true, seniorMode: true),
    ).pump(tester);
    expect(_dialog, findsOneWidget);
    expect(find.text(_l10n.anotherOne), findsNothing);
    expect(find.byTooltip(_l10n.addFavorite), findsNothing);
    expect(find.byTooltip(_l10n.welcomeSettings), findsNothing);
    expect(find.text(_l10n.done), findsOneWidget);
  });

  testWidgets('content without suggestions brings no card', (tester) async {
    await TestApp(
      welcome: true,
      content: ContentLibrary(
        version: 't',
        adhkar: [
          for (final d in devContent.of(WirdKind.morning))
            if (d.chapters.isEmpty) d,
        ],
      ),
    ).pump(tester);
    expect(_dialog, findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
