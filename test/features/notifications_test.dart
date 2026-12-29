import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/suggestions/suggestion_pool.dart';
import 'package:adhkari/features/suggestions/welcome_dialog.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

final _l10n = lookupAppLocalizations(const Locale('ar'));

Future<void> _openCenter(WidgetTester tester) async {
  ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
      .read(routerProvider)
      .push(AppRoutes.reminders)
      .ignore();
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _switch(String title) => find.widgetWithText(SwitchListTile, title);

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('dhikr notifications are off and ask before they turn on', (
    tester,
  ) async {
    _tall(tester);
    final app = TestApp();
    await app.pump(tester);
    await _openCenter(tester);
    expect(
      tester.widget<SwitchListTile>(_switch(_l10n.nudgesSwitch)).value,
      isFalse,
    );
    expect(app.reminders.requests, 0);

    await _tap(tester, _switch(_l10n.nudgesSwitch));
    expect(find.text(_l10n.permissionWhyNudges), findsOneWidget);
    await tester.tap(find.text(_l10n.allow).last);
    await tester.pumpAndSettle();
    var stored = await AppSettings.load(app.db);
    expect(stored.nudges.enabled, isTrue);
    expect(stored.nudgeOfferDone, isTrue);
    expect(find.text(_l10n.nudgesStop), findsOneWidget);

    await _tap(tester, find.widgetWithText(ChoiceChip, '٥'));
    await _tap(tester, find.text(_l10n.chapterHadiths));
    stored = await AppSettings.load(app.db);
    expect(stored.nudges.perDay, 5);
    expect(stored.nudges.types, isNot(contains(SuggestionType.hadith)));
  });

  testWidgets('the last type stays chosen', (tester) async {
    _tall(tester);
    final app = TestApp(
      settings: const AppSettings(
        onboarded: true,
        nudges: NudgeSettings(enabled: true, types: {SuggestionType.dua}),
      ),
    );
    await app.pump(tester);
    await _openCenter(tester);
    // The details are closed until asked for.
    expect(find.byType(CheckboxListTile), findsNothing);
    await _tap(tester, find.text(_l10n.showDetails));
    final box = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, _l10n.typeDuas),
    );
    expect(box.value, isTrue);
    expect(box.onChanged, isNull);
  });

  testWidgets('a refused permission leaves it off and shows the way', (
    tester,
  ) async {
    _tall(tester);
    final app = TestApp()..reminders.grants = false;
    await app.pump(tester);
    await _openCenter(tester);
    expect(find.text(_l10n.troubleStatusOff), findsOneWidget);
    expect(find.text(_l10n.sendTest), findsNothing);
    for (final title in [_l10n.nudgesSwitch, _l10n.fridayTitle]) {
      await _tap(tester, _switch(title));
      await tester.tap(find.text(_l10n.allow).last);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(_switch(title)).value, isFalse);
    }
    expect(find.text(_l10n.permissionDenied), findsOneWidget);
    final stored = await AppSettings.load(app.db);
    expect((stored.nudges.enabled, stored.nudges.friday), (false, false));
  });

  testWidgets('allowing from the status card brings the test button', (
    tester,
  ) async {
    _tall(tester);
    final app = TestApp();
    await app.pump(tester);
    await _openCenter(tester);
    await _tap(tester, find.widgetWithText(OutlinedButton, _l10n.allow));
    expect(find.text(_l10n.troubleStatusOn), findsOneWidget);
    await _tap(tester, find.text(_l10n.sendTest));
    expect(app.reminders.tests, 1);
  });

  testWidgets('stopping everything keeps the choices', (tester) async {
    _tall(tester);
    final app = TestApp(
      settings: const AppSettings(
        onboarded: true,
        nudges: NudgeSettings(enabled: true, friday: true),
      ),
    )..reminders.allowed = true;
    await app.pump(tester);
    await _openCenter(tester);
    await _tap(tester, _switch(_l10n.muteAll));
    expect(find.text(_l10n.allMuted), findsOneWidget);
    final stored = await AppSettings.load(app.db);
    expect(stored.muted, isTrue);
    expect((stored.nudges.enabled, stored.nudges.friday), (true, true));
  });

  group('fits a small phone with large text', () {
    // The longest text that may be suggested, alone in the content.
    final longest = suggestionPool(devContent).reduce(
      (a, b) =>
          normalizeForSearch(b.text).length > normalizeForSearch(a.text).length
          ? b
          : a,
    );
    final withVirtue = suggestionPool(devContent)
        .firstWhere((d) => d.virtue != null || d.virtueQuote != null);
    for (final language in AppLanguage.values) {
      for (final (theme, senior) in [
        (ThemeMode.dark, false),
        (ThemeMode.light, false),
        (ThemeMode.dark, true),
      ]) {
        final name = '${language.code} ${theme.name} ${senior ? 'senior' : ''}';
        testWidgets(name, (tester) async {
          useSmallScreen(tester, textScale: 2);
          for (final dhikr in [longest, withVirtue]) {
            final app = TestApp(
              welcome: true,
              content: ContentLibrary(version: 't', adhkar: [dhikr]),
              settings: AppSettings(
                onboarded: true,
                language: language,
                themeMode: theme,
                seniorMode: senior,
                nudges: const NudgeSettings(friday: true),
              ),
            );
            await app.pump(tester);
            expect(find.byType(WelcomeDialog), findsOneWidget);
            expect(tester.takeException(), isNull);
            await tester.tapAt(const Offset(2, 2));
            await tester.pumpAndSettle();
            // The whole home screen.
            for (var i = 0; i < 30; i++) {
              await tester.drag(find.byType(ListView), const Offset(0, -250));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
            // The end of the home screen was reached.
            expect(
              find.text(lookupAppLocalizations(language.locale).offerNudges),
              senior ? findsNothing : findsOneWidget,
            );
            await app.kill(tester);
          }
          final app = TestApp(
            settings: AppSettings(
              onboarded: true,
              language: language,
              themeMode: theme,
              seniorMode: senior,
              muted: true,
              nudges: const NudgeSettings(enabled: true, friday: true),
            ),
          );
          await app.pump(tester);
          await _openCenter(tester);
          for (var i = 0; i < 30; i++) {
            await tester.drag(
              find.byType(ListView).last,
              const Offset(0, -300),
            );
            await tester.pump();
            expect(tester.takeException(), isNull);
          }
        });
      }
    }
  });

  testWidgets('the card has targets and labels for assistive tools', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await TestApp(welcome: true).pump(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(find.bySemanticsLabel(_l10n.done), findsOneWidget);
    semantics.dispose();
  });
}
