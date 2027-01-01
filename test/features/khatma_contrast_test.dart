import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/family_khatma.dart';
import 'package:adhkari/core/khatma_code.dart';
import 'package:adhkari/core/settings.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

/// Without the real fonts: the test font draws solid boxes, which makes the
/// contrast measurement exact.
void main() {
  final family = FamilyKhatma(
    id: 'AAAAAAAA',
    title: 'البيت',
    endDay: '2026-04-08',
    members: divideJuz(['سارة', '', 'عمر']),
  );

  for (final language in AppLanguage.values) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('contrast with a khatma: ${language.code}, ${mode.name}', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(600, 6000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final semantics = tester.ensureSemantics();
        final app = TestApp(
          settings: AppSettings(
            onboarded: true,
            language: language,
            themeMode: mode,
          ),
        );
        await changeFamilyKhatmas(app.db, (_) => [family]);
        final own = await app.db.addKhatma(
          KhatmasCompanion.insert(
            name: '',
            startDay: '2026-03-10',
            endDay: const Value('2026-04-08'),
            fromIndex: 0,
            toIndex: 6235,
          ),
        );
        await app.pump(tester);
        final router = ProviderScope.containerOf(
          tester.element(find.byType(NavigationBar)),
        ).read(routerProvider);
        for (final route in [
          AppRoutes.home,
          AppRoutes.khatma,
          AppRoutes.khatmaNew,
          AppRoutes.khatmaEdit(own),
          AppRoutes.khatmaDone(own),
          AppRoutes.khatmaFamily,
          AppRoutes.khatmaFamilyOf(family.id),
        ]) {
          router.go(route);
          await tester.pumpAndSettle();
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }
        semantics.dispose();
      });
    }
  }
}
