import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/my_wird.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/counter_button.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/my_wird/add_adhkar_screen.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

void main() {
  final morning = devContent.of(WirdKind.morning);
  final once = morning.firstWhere((d) => d.repeat == 1);
  final thrice = morning.firstWhere((d) => d.repeat == 3);
  const day = '2026-03-10';

  Future<void> open(WidgetTester tester, TestApp app, String route) async {
    await app.pump(tester);
    ProviderScope.containerOf(tester.element(find.byType(NavigationBar)))
        .read(routerProvider)
        .go(route);
    await tester.pumpAndSettle();
  }

  Future<List<String>> ids(TestApp app) async => [
    for (final i in await app.db.myWird()) i.dhikrId,
  ];

  Future<TestApp> filled({AppSettings? settings, DateTime? now}) async {
    final app = TestApp(
      settings: settings ?? const AppSettings(onboarded: true),
      now: now,
    );
    await app.db.addToMyWird([(once.id, 1), (thrice.id, 2)]);
    return app;
  }

  testWidgets('from nothing: pick two adhkar and see them listed', (
    tester,
  ) async {
    final app = TestApp();
    await open(tester, app, AppRoutes.library);
    await tester.tap(find.text('وردي'));
    await tester.pumpAndSettle();
    expect(find.byIcon(AppIcons.edit), findsNothing);
    await tester.tap(find.text('ضيف أذكار'));
    await tester.pumpAndSettle();
    expect(find.byType(AddAdhkarScreen), findsOneWidget);
    // Nothing to add yet.
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    final previews = find.byType(DhikrPreview);
    final picked = [
      tester.widget<DhikrPreview>(previews.at(0)).dhikr,
      tester.widget<DhikrPreview>(previews.at(1)).dhikr,
    ];
    await tester.tap(previews.at(1));
    await tester.tap(previews.at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ضيف المختار (٢)'));
    await tester.pumpAndSettle();

    // In the order of the picking, with the numbers of the content.
    expect(await ids(app), [picked[1].id, picked[0].id]);
    expect(
      [for (final i in await app.db.myWird()) i.times],
      [picked[1].repeat, picked[0].repeat],
    );
    expect(find.byType(DhikrTile), findsWidgets);
    expect(find.text('ابدأ'), findsOneWidget);
  });

  testWidgets('the picker searches, and keeps what is in the wird', (
    tester,
  ) async {
    final app = await filled();
    await open(tester, app, AppRoutes.myWirdAdd);
    await tester.enterText(
      find.byType(TextField),
      once.words.take(3).join(' '),
    );
    await tester.pumpAndSettle();
    final card = find.byWidgetPredicate(
      (w) => w is DhikrPreview && w.dhikr.id == once.id,
    );
    expect(card, findsOneWidget);
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField), 'zzzzzz');
    await tester.pumpAndSettle();
    expect(find.byType(DhikrPreview), findsNothing);
  });

  testWidgets('reading counts the chosen times to the closing view', (
    tester,
  ) async {
    final app = await filled();
    await open(tester, app, AppRoutes.myWird);
    await tester.tap(find.text('ابدأ'));
    await tester.pumpAndSettle();
    final counter = find.byType(CounterButton);
    Future<void> count() async {
      await tester.tap(counter);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
    }

    await count();
    // Two times, as chosen, and not the three of the content.
    expect(tester.widget<CounterButton>(counter).total, '٢');
    await count();
    expect(app.platform.screenOn, isTrue);
    await count();
    expect(find.text('خلصت وردي'), findsOneWidget);
    expect((await app.db.myWirdDay(day))!.completedAt, isNotNull);
    // The wirds of the content know nothing about it.
    expect(await app.db.countsOf(day, WirdKind.morning), isEmpty);

    await tester.tap(find.text('ارجع لوردي'));
    await tester.pumpAndSettle();
    expect(app.platform.screenOn, isFalse);
    expect(find.text('ابدأ'), findsNothing);
    expect(find.text('تم'), findsWidgets);
  });

  testWidgets('a card opens the reading there, and the place is kept', (
    tester,
  ) async {
    final app = await filled();
    await open(tester, app, AppRoutes.myWird);
    await tester.tap(find.byType(DhikrTile).at(1));
    await tester.pumpAndSettle();
    expect(tester.widget<CounterButton>(find.byType(CounterButton)).total, '٢');
    await tester.tap(find.byType(CounterButton));
    await tester.pumpAndSettle();

    await app.kill(tester);
    await open(tester, app, AppRoutes.myWird);
    await tester.tap(find.text('كمّل'));
    await tester.pumpAndSettle();
    final counter = tester.widget<CounterButton>(find.byType(CounterButton));
    expect((counter.done, counter.total), ('١', '٢'));
  });

  testWidgets('a new day starts over, by the day of the settings', (
    tester,
  ) async {
    // Two at night still belongs to the day before.
    final app = await filled(now: DateTime(2026, 3, 11, 2));
    await app.db.saveMyWirdStep(
      day: day,
      dhikrId: once.id,
      count: 1,
      skipped: false,
      currentId: once.id,
    );
    await open(tester, app, AppRoutes.myWird);
    expect(find.text('كمّل'), findsOneWidget);
    await app.kill(tester);
    app.now = DateTime(2026, 3, 11, 9);
    await open(tester, app, AppRoutes.myWird);
    expect(find.text('ابدأ'), findsOneWidget);
  });

  testWidgets('editing: the times, removing with undo, and back', (
    tester,
  ) async {
    final app = await filled();
    await open(tester, app, AppRoutes.library);
    await tester.tap(find.text('وردي'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(AppIcons.edit));
    await tester.pumpAndSettle();
    final first = find.byKey(ValueKey(once.id));
    Finder inFirst(IconData icon) =>
        find.descendant(of: first, matching: find.byIcon(icon));

    // One is the least.
    await tester.tap(inFirst(AppIcons.remove));
    await tester.pumpAndSettle();
    expect((await app.db.myWird()).first.times, 1);
    await tester.tap(inFirst(AppIcons.add));
    await tester.pumpAndSettle();
    await tester.tap(inFirst(AppIcons.add));
    await tester.pumpAndSettle();
    expect((await app.db.myWird()).first.times, 3);

    // Holding goes on.
    final hold = await tester.startGesture(
      tester.getCenter(inFirst(AppIcons.add)),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 300));
    await hold.up();
    await tester.pumpAndSettle();
    expect((await app.db.myWird()).first.times, greaterThan(5));

    await tester.tap(inFirst(AppIcons.trash));
    await tester.pumpAndSettle();
    expect(await ids(app), [thrice.id]);
    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();
    expect(await ids(app), [once.id, thrice.id]);
    expect((await app.db.myWird()).first.times, greaterThan(5));

    // Back ends the editing first.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byIcon(AppIcons.trash), findsNothing);
    expect(find.byType(DhikrTile), findsWidgets);
  });

  testWidgets('editing: dragging reorders', (tester) async {
    final app = await filled();
    await open(tester, app, AppRoutes.myWird);
    await tester.tap(find.byIcon(AppIcons.edit));
    await tester.pumpAndSettle();
    final handles = find.byIcon(AppIcons.drag);
    final from = tester.getCenter(handles.at(0));
    final drag = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(0, 40));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(await ids(app), [thrice.id, once.id]);
  });

  testWidgets('editing: screen readers and senior mode move up and down', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final app = await filled(
      settings: const AppSettings(onboarded: true, seniorMode: true),
    );
    await open(tester, app, AppRoutes.myWird);
    await tester.tap(find.byIcon(AppIcons.edit));
    await tester.pumpAndSettle();
    final actions = <String>{};
    void visit(SemanticsNode node) {
      for (final id in node.getSemanticsData().customSemanticsActionIds ?? []) {
        actions.add(CustomSemanticsAction.getAction(id)!.label!);
      }
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(
      tester
          .binding
          .renderViews
          .first
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!,
    );
    // Offered by the list, in the words of Material.
    expect(actions.length, greaterThanOrEqualTo(2));

    await tester.ensureVisible(find.byIcon(AppIcons.moveDown).first);
    await tester.tap(find.byIcon(AppIcons.moveDown).first);
    await tester.pumpAndSettle();
    expect(await ids(app), [thrice.id, once.id]);
    semantics.dispose();
  });

  testWidgets('a dhikr is added from its screen, with undo', (tester) async {
    final app = TestApp();
    await open(tester, app, AppRoutes.dhikr(once.id));
    await tester.ensureVisible(find.text('ضيفه لوردي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ضيفه لوردي'));
    await tester.pumpAndSettle();
    expect(find.text('في وردي'), findsOneWidget);
    expect(find.text('اتضاف لوردك'), findsOneWidget);
    expect(await ids(app), [once.id]);
    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();
    expect(await ids(app), isEmpty);
    expect(find.text('ضيفه لوردي'), findsOneWidget);
  });

  testWidgets('in the sheet, a second tap puts it back as it was', (
    tester,
  ) async {
    final app = await filled();
    await open(tester, app, AppRoutes.myWirdReading(at: thrice.id));
    await tester.tap(find.byIcon(AppIcons.info));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('في وردي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('في وردي'));
    await tester.pumpAndSettle();
    expect(await ids(app), [once.id]);
    await tester.tap(find.text('ضيفه لوردي'));
    await tester.pumpAndSettle();
    expect(await ids(app), [once.id, thrice.id]);
    expect((await app.db.myWird()).last.times, 2);
  });

  testWidgets('a short hadith cannot be added', (tester) async {
    final hadith = devContent.inChapter(Chapter.hadiths).first;
    await open(tester, TestApp(), AppRoutes.dhikr(hadith.id));
    await tester.tap(find.byIcon(AppIcons.info));
    await tester.pumpAndSettle();
    expect(find.text('ضيفه لوردي'), findsNothing);
  });

  testWidgets('a record that the content no longer has is skipped', (
    tester,
  ) async {
    final app = TestApp();
    await app.db.addToMyWird([('gone', 4)]);
    await open(tester, app, AppRoutes.myWird);
    expect(find.text('ضيف أذكار'), findsOneWidget);
    await app.kill(tester);
    await open(tester, app, AppRoutes.myWirdReading());
    expect(find.text('مفيش أذكار في وردك.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(resolveMyWird(devContent, await app.db.myWird()), isEmpty);
  });

  final screens = {
    'empty': (AppRoutes.myWird, false),
    'list': (AppRoutes.myWird, true),
    'picker': (AppRoutes.myWirdAdd, true),
    'reading': (AppRoutes.myWirdReading(), true),
    'library': (AppRoutes.library, true),
    'edit': (AppRoutes.myWird, true),
  };
  final settings = [
    const AppSettings(onboarded: true, themeMode: ThemeMode.light),
    const AppSettings(onboarded: true, seniorMode: true),
    const AppSettings(
      onboarded: true,
      themeMode: ThemeMode.light,
      language: AppLanguage.english,
    ),
  ];
  for (final MapEntry(key: name, value: (route, full)) in screens.entries) {
    Future<void> show(WidgetTester tester, AppSettings s) async {
      final app = full ? await filled(settings: s) : TestApp(settings: s);
      await open(tester, app, route);
      if (name == 'edit') {
        await tester.tap(find.byIcon(AppIcons.edit));
        await tester.pumpAndSettle();
      }
    }

    testWidgets('$name: labels, touch targets and contrast', (tester) async {
      tester.view.physicalSize = const Size(600, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      for (final s in settings) {
        await show(tester, s);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }
      semantics.dispose();
    });

    testWidgets('$name: no overflow on a small phone at 200% text', (
      tester,
    ) async {
      useSmallScreen(tester, textScale: 2);
      for (final s in settings) {
        await show(tester, s);
        expect(tester.takeException(), isNull);
        final scrollable = find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axis == Axis.vertical,
            )
            .hitTestable();
        for (var i = 0; i < 15 && scrollable.evaluate().isNotEmpty; i++) {
          await tester.drag(scrollable.first, const Offset(0, -250));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      }
    });
  }
}
