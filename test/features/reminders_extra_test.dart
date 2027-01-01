import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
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

void main() {
  setUpAll(loadAppFonts);

  testWidgets('the second reminder is offered under an enabled wird', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = TestApp(
      settings: AppSettings(
        onboarded: true,
        reminders: {
          ...AppSettings.defaultReminders,
          WirdKind.morning: AppSettings.defaultReminders[WirdKind.morning]!
              .copyWith(enabled: true),
        },
      ),
    );
    await app.pump(tester);
    await _openCenter(tester);
    // One wird is on, so one offer.
    await _tap(tester, find.text(_l10n.remAgainRow));
    await _tap(
      tester,
      find.text(_l10n.remAgainAfter(_l10n.remMinutes(30, '٣٠'))),
    );
    final stored = await AppSettings.load(app.db);
    expect(stored.reminders[WirdKind.morning]!.again, 30);
    expect(
      find.text(_l10n.remAgainSet(_l10n.remMinutes(30, '٣٠'))),
      findsOneWidget,
    );
  });

  testWidgets('occasions and fasting sit together and start off', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = TestApp();
    await app.pump(tester);
    await _openCenter(tester);
    for (final title in [
      _l10n.seasonFridaySwitch,
      _l10n.seasonSuhoorSwitch,
      _l10n.remImsakSwitch,
      _l10n.remFastMonThu,
      _l10n.remFastWhiteSwitch,
    ]) {
      final row = find.widgetWithText(SwitchListTile, title);
      await tester.scrollUntilVisible(
        row,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(tester.widget<SwitchListTile>(row).value, isFalse);
    }
    expect(find.text(_l10n.remFastTime), findsNothing);
    await _tap(
      tester,
      find.widgetWithText(SwitchListTile, _l10n.remFastMonThu),
    );
    await tester.tap(find.text(_l10n.allow).last);
    await tester.pumpAndSettle();
    final stored = await AppSettings.load(app.db);
    expect(stored.seasons.mondayThursday, isTrue);
    expect(find.text(_l10n.remFastTime), findsOneWidget);
  });
}
