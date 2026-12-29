import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/settings/tilawa_card.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<void> open(WidgetTester tester, TestApp app) async {
    await app.pump(tester);
    ProviderScope.containerOf(tester.element(find.byType(NavigationBar)))
        .read(routerProvider)
        .push(AppRoutes.settings)
        .ignore();
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    final finder = find.text(text);
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  for (final language in AppLanguage.values) {
    final l10n = lookupAppLocalizations(language.locale);
    testWidgets('opens and sends the site, ${language.name}', (tester) async {
      useSmallScreen(tester, textScale: 2);
      final app = TestApp(
        settings: AppSettings(onboarded: true, language: language),
      );
      await open(tester, app);
      await tap(tester, l10n.tilawaOpen);
      expect(app.platform.links, [tilawaUrl]);
      await tap(tester, l10n.tilawaSend);
      expect(app.platform.shared, contains(tilawaUrl));
      app.platform.canShare = false;
      await tap(tester, l10n.tilawaSend);
      expect(find.text(l10n.tilawaFailed), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
