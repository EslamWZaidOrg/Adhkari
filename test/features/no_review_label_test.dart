import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

final _label = find.textContaining(RegExp('لم يُراجع|Not reviewed'));

void main() {
  setUpAll(loadAppFonts);

  for (final language in AppLanguage.values) {
    testWidgets(
      'no screen says that a text is not reviewed, ${language.name}',
      (tester) async {
        tester.view.physicalSize = const Size(412, 2000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final dhikr = devContent.of(WirdKind.morning).first;
        // The dev content is what the label used to be shown on.
        expect(dhikr.reviewed, isFalse);
        await TestApp(
          settings: AppSettings(
            onboarded: true,
            language: language,
            showTranslation: true,
          ),
        ).pump(tester);
        final l10n = lookupAppLocalizations(Locale(language.code));
        final router = ProviderScope.containerOf(
          tester.element(find.byType(NavigationBar)),
        ).read(routerProvider);
        final routes = [
          AppRoutes.home,
          AppRoutes.library,
          AppRoutes.tasbih,
          AppRoutes.wird(WirdKind.morning),
          AppRoutes.chapter(Chapter.distress),
          AppRoutes.dhikr(devContent.inChapter(Chapter.distress).first.id),
          AppRoutes.memorizeDhikr(dhikr.id),
          AppRoutes.session(WirdKind.morning),
        ];
        for (final route in routes) {
          router.go(route);
          await tester.pumpAndSettle();
          expect(_label, findsNothing, reason: route);
        }
        // The documentation sheet and the share sheet of the reading.
        await tester.tap(find.byTooltip(l10n.documentation));
        await tester.pumpAndSettle();
        expect(_label, findsNothing);
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(l10n.share).first);
        await tester.pumpAndSettle();
        expect(_label, findsNothing);
      },
    );
  }
}
