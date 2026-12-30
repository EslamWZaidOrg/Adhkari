import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/home_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

Future<void> _open(WidgetTester tester, TestApp app, String route) async {
  await app.pump(tester);
  ProviderScope.containerOf(tester.element(find.byType(NavigationBar)))
      .read(routerProvider)
      .go(route);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the Hijri date is adjusted within two days, shown live', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = TestApp(now: DateTime(2026, 3, 10, 8));
    await _open(tester, app, AppRoutes.settingsDay);

    expect(find.text('من غير تعديل'), findsOneWidget);
    expect(find.text('٢١ رمضان ١٤٤٧ هـ'), findsOneWidget);
    final later = find.byTooltip('قدّم التاريخ الهجري يوم');
    await tester.tap(later);
    await tester.pumpAndSettle();
    expect(find.text('+١'), findsOneWidget);
    expect(find.text('٢٢ رمضان ١٤٤٧ هـ'), findsOneWidget);
    await tester.tap(later);
    await tester.pumpAndSettle();
    await tester.tap(later);
    await tester.pumpAndSettle();
    expect((await AppSettings.load(app.db)).hijriAdjustment, 2);

    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byTooltip('رجّع التاريخ الهجري يوم'));
      await tester.pumpAndSettle();
    }
    expect((await AppSettings.load(app.db)).hijriAdjustment, -2);
    expect(find.text('١٩ رمضان ١٤٤٧ هـ'), findsOneWidget);
  });

  testWidgets('the calendar tells which wirds were finished on a day', (
    tester,
  ) async {
    final app = TestApp();
    await app.db.saveStep(
      day: '2026-03-05',
      kind: WirdKind.evening,
      dhikrId: 'x',
      count: 1,
      skipped: false,
      currentId: 'x',
    );
    await app.db.markCompleted('2026-03-05', WirdKind.evening, app.now);
    await _open(tester, app, AppRoutes.progress);

    expect(
      find.bySemanticsLabel('٥ مارس، قريت فيه، خلصت أذكار المساء'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('٦ مارس'), findsOneWidget);
    expect(find.text('أيام قريت فيها'), findsOneWidget);
    expect(find.text('أوراد خلصتها'), findsOneWidget);
    expect(find.textContaining('رمضان – شوال'), findsOneWidget);

    await tester.tap(find.byTooltip('الشهر اللي فات'));
    await tester.pumpAndSettle();
    expect(find.text('أيام قريت فيها'), findsNothing);
  });

  testWidgets('the last seven days are read out, or said to be empty', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    const empty = 'لما تخلص ورد هيظهر هنا.';
    final app = TestApp();
    await _open(tester, app, AppRoutes.progress);
    expect(find.text(empty), findsOneWidget);
    expect(find.byKey(const ValueKey('bar-2026-03-10')), findsNothing);

    for (final kind in [WirdKind.morning, WirdKind.evening]) {
      await app.db.saveStep(
        day: '2026-03-08',
        kind: kind,
        dhikrId: 'x',
        count: 1,
        skipped: false,
        currentId: 'x',
      );
      await app.db.markCompleted('2026-03-08', kind, app.now);
    }
    await tester.pumpAndSettle();
    expect(find.text(empty), findsNothing);
    // Seven days, ending today.
    for (var day = 4; day <= 10; day++) {
      final key = ValueKey('bar-2026-03-${'$day'.padLeft(2, '0')}');
      expect(find.byKey(key), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('bar-2026-03-03')), findsNothing);
    expect(
      find.bySemanticsLabel('الأحد ٨ مارس: أوراد خلصتها ٢'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('the introduction can be skipped at once', (tester) async {
    final app = TestApp(settings: const AppSettings());
    await app.pump(tester);
    await tester.tap(
      find.text(lookupAppLocalizations(const Locale('ar')).skipIntro),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(app.reminders.requests, 0);
    expect((await AppSettings.load(app.db)).onboarded, isTrue);
  });
}
