import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/home_screen.dart';
import 'package:adhkari/features/reminders/link_opener.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/reminder_ask.dart';
import 'package:adhkari/features/reminders/reminder_kinds.dart';
import 'package:adhkari/features/reminders/reminder_rules.dart';
import 'package:adhkari/features/share/share_card.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/features/share_today/share_pick.dart';
import 'package:adhkari/features/share_today/share_today_card.dart';
import 'package:adhkari/features/suggestions/welcome_dialog.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

final _l10n = lookupAppLocalizations(const Locale('ar'));

/// A Tuesday, a Thursday evening and a Friday morning.
final _tuesday = DateTime(2026, 3, 10, 8);
final _thursday = DateTime(2026, 3, 12, 17, 5);
final _friday = DateTime(2026, 3, 13, 9);

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

String _card(WidgetTester tester) =>
    tester.widget<SharePreview>(find.byType(SharePreview)).dhikr.id;

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String _inSheet(WidgetTester tester) =>
    tester.widget<ShareSheet>(find.byType(ShareSheet)).dhikr.id;

void main() {
  setUpAll(loadAppFonts);

  // With the real fonts, so that the sizes are those of a phone.
  test('every record that may be offered makes a readable Status', () {
    for (final dhikr in [
      ...dailySharePool(devContent),
      for (final id in weeklyShareIds) ?devContent.byId(id),
    ]) {
      final data = shareCardData(dhikr, const AppSettings());
      expect(storyFontSize(data), greaterThanOrEqualTo(48), reason: dhikr.id);
    }
  });

  testWidgets('the card has a picture, one button and another one', (
    tester,
  ) async {
    _tall(tester);
    final app = TestApp(now: _tuesday);
    await app.pump(tester);
    expect(find.text(_l10n.dailyTitle), findsOneWidget);
    expect(find.byType(ShareCard), findsOneWidget);
    final first = _card(tester);
    await _tap(tester, find.text(_l10n.homeSendWhatsApp));
    expect(_inSheet(tester), first);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await _tap(tester, find.text(_l10n.dailyAnother));
    final second = _card(tester);
    expect(second, isNot(first));
    // Also after a restart.
    await app.kill(tester);
    await app.pump(tester);
    expect(_card(tester), second);
    // A new day starts over with its own.
    await app.kill(tester);
    app.now = _tuesday.add(const Duration(days: 1));
    await app.pump(tester);
    expect(
      _card(tester),
      dailyShare(dailySharePool(devContent), '2026-03-11')!.id,
    );
  });

  testWidgets('shows the weekly picture on Thursday and on Friday', (
    tester,
  ) async {
    _tall(tester);
    final app = TestApp(now: DateTime(2026, 3, 12, 16, 59));
    await app.pump(tester);
    expect(find.text(_l10n.dailyTitle), findsOneWidget);
    // The clock passes 17:00 while the app is open.
    app.now = _thursday;
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.dailyThursdayTitle), findsOneWidget);
    final thursday = _card(tester);
    expect(
      thursday,
      weeklyShare(devContent, ShareSlot.thursday, _thursday)!.id,
    );
    await app.kill(tester);
    app.now = _friday;
    await app.pump(tester);
    expect(find.text(_l10n.dailyFridayTitle), findsOneWidget);
    expect(_card(tester), isNot(thursday));
  });

  testWidgets('the welcome card shows the same text', (tester) async {
    _tall(tester);
    final app = TestApp(now: _friday, welcome: true);
    await app.pump(tester);
    expect(find.byType(WelcomeDialog), findsOneWidget);
    await tester.tap(find.text(_l10n.anotherOne));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.done));
    await tester.pumpAndSettle();
    expect(
      _card(tester),
      weeklyShare(devContent, ShareSlot.friday, _friday, step: 1)!.id,
    );
  });

  testWidgets('senior mode has the picture and the button', (tester) async {
    _tall(tester);
    await TestApp(
      settings: const AppSettings(onboarded: true, seniorMode: true),
    ).pump(tester);
    expect(find.byType(SharePreview), findsOneWidget);
    expect(find.text(_l10n.homeSendWhatsApp), findsOneWidget);
    expect(find.text(_l10n.dailyAnother), findsNothing);
  });

  testWidgets('content without records has no card', (tester) async {
    _tall(tester);
    await TestApp(
      content: ContentLibrary(version: 't', adhkar: const []),
    ).pump(tester);
    expect(find.byType(ShareTodayCard), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final language in AppLanguage.values) {
    for (final senior in [false, true]) {
      testWidgets('fits a small phone, ${language.name} senior $senior', (
        tester,
      ) async {
        useSmallScreen(tester, textScale: 2);
        await TestApp(
          now: _friday,
          settings: AppSettings(
            onboarded: true,
            language: language,
            seniorMode: senior,
          ),
        ).pump(tester);
        for (var i = 0; i < 12; i++) {
          await tester.drag(find.byType(ListView), const Offset(0, -250));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }
  }

  group('a tapped notification', () {
    final record = weeklyShare(devContent, ShareSlot.thursday, _thursday)!;

    testWidgets('opens the sheet of its record when the app was closed', (
      tester,
    ) async {
      // The next day, when the card already shows another one.
      await TestApp(
        now: _friday,
        welcome: true,
        launch: SharePictureTarget(record.id),
      ).pump(tester);
      expect(_inSheet(tester), record.id);
      expect(find.byType(WelcomeDialog), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('opens one sheet while the app runs', (tester) async {
      final app = TestApp(welcome: true);
      await app.pump(tester);
      final opener = _container(tester).read(linkOpenerProvider);
      opener.open(SharePictureTarget(record.id));
      await tester.pumpAndSettle();
      opener.open(SharePictureTarget(record.id));
      await tester.pumpAndSettle();
      expect(find.byType(ShareSheet), findsOneWidget);
      expect(find.byType(WelcomeDialog), findsNothing);
    });

    testWidgets('of a record that is gone opens home', (tester) async {
      await TestApp(launch: const SharePictureTarget('gone')).pump(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(ShareSheet), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('the switches', () {
    Future<SharePictures> turnOn(
      WidgetTester tester, {
      required bool grants,
    }) async {
      final app = TestApp()..reminders.grants = grants;
      await app.pump(tester);
      await _container(tester)
          .read(reminderAskProvider)
          .turnOn(const ReminderChoice({ReminderKind.weeklyPictures}));
      await tester.pumpAndSettle();
      return (await AppSettings.load(app.db)).pictures;
    }

    testWidgets('are on for who says yes to reminders', (tester) async {
      final pictures = await turnOn(tester, grants: true);
      expect((pictures.thursday, pictures.friday), (true, true));
    });

    testWidgets('are kept for later when notifications are refused', (
      tester,
    ) async {
      final pictures = await turnOn(tester, grants: false);
      expect((pictures.thursday, pictures.friday), (true, true));
    });

    testWidgets('have a row each in the notification center', (tester) async {
      _tall(tester);
      final app = TestApp()..reminders.allowed = true;
      await app.pump(tester);
      _container(tester)
          .read(routerProvider)
          .push(AppRoutes.reminders)
          .ignore();
      await tester.pumpAndSettle();
      await _tap(tester, find.text(_l10n.dailyFridayTitle).last);
      final pictures = (await AppSettings.load(app.db)).pictures;
      expect((pictures.thursday, pictures.friday), (false, true));
      expect(
        find.byTooltip('${_l10n.editReminderTime}: ${_l10n.dailyFridayTitle}'),
        findsOneWidget,
      );
    });
  });
}
