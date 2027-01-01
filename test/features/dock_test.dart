import 'dart:ui' show Tristate;

import 'package:adhkari/app/bottom_dock.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/widgets/glyphs.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/home_screen.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/prayer/prayer_times_screen.dart';
import 'package:adhkari/features/quran/quran_home_screen.dart';
import 'package:adhkari/features/tasbih/tasbih_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

Finder _tab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Rect _dock(WidgetTester tester) => tester.getRect(
  find.descendant(
    of: find.byType(BottomDock),
    matching: find.byType(NavigationBar),
  ),
);

Rect _halo(WidgetTester tester) =>
    tester.getRect(find.byKey(const ValueKey('dock-halo')));

Future<void> _go(WidgetTester tester, String route) async {
  ProviderScope.containerOf(tester.element(find.byType(NavigationBar)))
      .read(routerProvider)
      .go(route);
  await tester.pumpAndSettle();
}

/// Scrolls the list of the screen on top to its end.
Future<void> _toTheEnd(WidgetTester tester, Finder screen) async {
  // The list of the screen, not the one inside its search field.
  final scrollable = find
      .descendant(
        of: find.descendant(
          of: screen,
          matching: find.byWidgetPredicate(
            (w) => w is ListView || w is CustomScrollView,
          ),
        ),
        matching: find.byType(Scrollable),
      )
      .first;
  for (var i = 0; i < 40; i++) {
    final position = tester.state<ScrollableState>(scrollable).position;
    if (position.pixels >= position.maxScrollExtent) break;
    await tester.drag(scrollable, const Offset(0, -400), warnIfMissed: false);
    await tester.pumpAndSettle();
  }
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('says which tab is selected and where it is', (tester) async {
    final semantics = tester.ensureSemantics();
    await TestApp().pump(tester);
    const labels = ['الرئيسية', 'القرآن', 'الأذكار', 'الصلاة', 'السبحة'];
    for (var i = 0; i < labels.length; i++) {
      await tester.tap(_tab(labels[i]));
      await tester.pumpAndSettle();
      for (var j = 0; j < labels.length; j++) {
        final node = tester.getSemantics(_tab(labels[j]));
        expect(
          node.flagsCollection.isSelected,
          i == j ? Tristate.isTrue : Tristate.isFalse,
          reason: '${labels[j]} while ${labels[i]} is open',
        );
        expect(node.label, contains('من 5'));
      }
    }
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });

  testWidgets('fills the icon of the selected tab and slides the halo to it', (
    tester,
  ) async {
    await TestApp().pump(tester);
    Finder icon(IconData data) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.byIcon(data),
    );
    expect(icon(AppIcons.homeFill), findsOneWidget);
    expect(icon(AppIcons.library), findsOneWidget);
    final first = _halo(tester);
    // Arabic: the first tab is on the right.
    expect(first.center.dx, greaterThan(_dock(tester).center.dx));

    await tester.tap(_tab('السبحة'));
    await tester.pumpAndSettle();
    expect(icon(AppIcons.home), findsOneWidget);
    expect(icon(AppIcons.homeFill), findsNothing);
    expect(
      tester.widgetList<TasbihGlyph>(find.byType(TasbihGlyph)).single.filled,
      isTrue,
    );
    expect(_halo(tester).center.dx, lessThan(first.center.dx));
  });

  testWidgets('a tap on the current tab returns to its root', (tester) async {
    await TestApp().pump(tester);
    await tester.tap(_tab('الأذكار'));
    await tester.pumpAndSettle();
    await tester.tap(_tab('الأذكار'));
    await tester.pumpAndSettle();
    expect(find.byType(LibraryScreen), findsOneWidget);
  });

  testWidgets('has the same five tabs in senior mode', (tester) async {
    final semantics = tester.ensureSemantics();
    await TestApp(
      settings: const AppSettings(onboarded: true, seniorMode: true),
    ).pump(tester);
    expect(_tab('الصلاة'), findsOneWidget);
    await tester.tap(_tab('السبحة'));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(_tab('السبحة')).label, contains('من 5'));
    expect(
      _halo(tester).width,
      closeTo(_dock(tester).width / 5 - 2 * BottomDock.haloInset, 0.5),
    );
    semantics.dispose();
  });

  testWidgets('floats above the system bar', (tester) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    // Three buttons.
    tester.view.padding = const FakeViewPadding(bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    addTearDown(tester.view.reset);
    await TestApp().pump(tester);
    final dock = _dock(tester);
    expect(dock.bottom, lessThanOrEqualTo(892 - 48 - 8));
    expect(dock.left, greaterThanOrEqualTo(12));
    expect(dock.right, lessThanOrEqualTo(412 - 12));
  });

  for (final language in AppLanguage.values) {
    for (final senior in [false, true]) {
      testWidgets(
        'fits 320 dp at 200% text, ${language.name}, senior $senior',
        (tester) async {
          useSmallScreen(tester, textScale: 2);
          await TestApp(
            settings: AppSettings(
              onboarded: true,
              language: language,
              seniorMode: senior,
            ),
          ).pump(tester);
          expect(tester.takeException(), isNull);
          final dock = _dock(tester);
          final labels = find.descendant(
            of: find.byType(NavigationBar),
            matching: find.byType(RichText),
          );
          for (final element in labels.evaluate()) {
            final paragraph = element.renderObject! as dynamic;
            final rect = tester.getRect(find.byWidget(element.widget));
            expect(rect.top, greaterThanOrEqualTo(dock.top));
            expect(rect.bottom, lessThanOrEqualTo(dock.bottom));
            // A word of the label that was cut would end in an ellipsis.
            expect(paragraph.didExceedMaxLines, isFalse);
            // Nor may a word be broken over two lines.
            final text = paragraph.text.toPlainText() as String;
            final boxes = paragraph.getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: text.length),
            ) as List<TextBox>;
            expect({for (final box in boxes) box.top}.length, 1, reason: text);
          }
        },
      );
    }
  }

  testWidgets('hides nothing at the end of a tab', (tester) async {
    useSmallScreen(tester, textScale: 2);
    await TestApp(settings: AppSettings(onboarded: true, prayer: cairo))
        .pump(tester);
    for (final (route, screen) in [
      (AppRoutes.home, HomeScreen),
      (AppRoutes.quran, QuranHomeScreen),
      (AppRoutes.library, LibraryScreen),
      (AppRoutes.prayerTab, PrayerTimesScreen),
      (AppRoutes.tasbih, TasbihScreen),
    ]) {
      await _go(tester, route);
      await _toTheEnd(tester, find.byType(screen));
      final top = tester.getRect(find.byType(BottomDock)).top;
      final last = find.descendant(
        of: find.byType(screen),
        matching: find.byWidgetPredicate((w) => w is Text || w is Icon),
      );
      for (final element in last.evaluate()) {
        final box = element.renderObject! as RenderBox;
        final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
        expect(bottom, lessThanOrEqualTo(top + 16), reason: route);
      }
    }
  });

  testWidgets('keeps a snack bar above itself', (tester) async {
    await TestApp().pump(tester);
    ScaffoldMessenger.of(tester.element(find.byType(HomeScreen)))
        .showSnackBar(const SnackBar(content: Text('note')));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(SnackBar)).bottom,
      lessThanOrEqualTo(_dock(tester).top),
    );
  });

  testWidgets('keeps the sheets of a tab above itself', (tester) async {
    await TestApp().pump(tester);
    await tester.tap(_tab('السبحة'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('السجل'));
    await tester.pumpAndSettle();
    // The barrier covers the dock too: a tap there closes the sheet.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });
}
