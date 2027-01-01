import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/library/saved_screen.dart';
import 'package:adhkari/features/tasbih/tasbih_controller.dart';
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

final _presets = tasbihPresets(devContent);
final _counter = find.byKey(const ValueKey('tasbih-counter'));

void main() {
  test('presets are short, repeated and listed once', () {
    expect(_presets, isNotEmpty);
    final texts = <String>{};
    for (final dhikr in _presets) {
      final text = normalizeForSearch(dhikr.text);
      expect(dhikr.repeat, greaterThan(1));
      expect(
        text.replaceAll(' ', '').length,
        lessThanOrEqualTo(tasbihPresetMaxLetters),
      );
      expect(texts.add(text), isTrue);
    }
  });

  testWidgets('two quick resets log the count once', (tester) async {
    final app = TestApp();
    await _open(tester, app, AppRoutes.tasbih);
    await tester.tap(_counter);
    await tester.tap(_counter);
    await tester.pumpAndSettle();

    final tasbih = ProviderScope.containerOf(
      tester.element(find.byType(NavigationBar)),
    ).read(tasbihProvider.notifier);
    await Future.wait([tasbih.finish(), tasbih.finish()]);
    await tester.pumpAndSettle();
    expect((await app.db.select(app.db.tasbihEntries).getSingle()).count, 2);
  });

  testWidgets('a preset sets the target after saving the count', (
    tester,
  ) async {
    final app = TestApp();
    await _open(tester, app, AppRoutes.tasbih);
    await tester.tap(_counter);
    await tester.tap(_counter);
    await tester.pumpAndSettle();

    final dhikr = _presets.first;
    await tester.tap(find.byTooltip('أذكار جاهزة'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text(
          dhikr.text.replaceAll('\n', ' '),
          findRichText: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    // The count of before stays with counting without a text.
    expect(await app.db.select(app.db.tasbihEntries).get(), isEmpty);
    expect(find.byType(DhikrText), findsOneWidget);
    expect(find.text('٠'), findsOneWidget);

    await app.kill(tester);
    await _open(tester, app, AppRoutes.tasbih);
    expect(find.byType(DhikrText), findsOneWidget);
    expect(
      await app.db.readValue('tasbih'),
      contains(tasbihCountId(devContent, dhikr)),
    );

    for (var i = 0; i < dhikr.repeat && i < 200; i++) {
      await tester.tap(_counter);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('وصلت للهدف'), findsOneWidget);

    await tester.tap(find.byTooltip('شيل الذكر'));
    await tester.pumpAndSettle();
    expect(find.byType(DhikrText), findsNothing);
    expect(find.text('وصلت للهدف'), findsNothing);
    expect(find.text('دورات من ٣٣'), findsOneWidget);
    expect(find.text('٢'), findsOneWidget);
  });

  test('a bead passes only when its share of the goal is counted', () {
    expect(tasbihBeads(0, null), 0);
    expect(tasbihBeads(33, null), 33);
    expect(tasbihBeads(34, null), 1);
    expect(tasbihBeads(66, null), 33);
    expect(tasbihBeads(3, 100), 0);
    expect(tasbihBeads(99, 100), 32);
    expect(tasbihBeads(100, 100), 33);
    expect(tasbihBeads(150, 100), 33);
    expect(tasbihBeads(1, 3), 11);
  });

  test('the buttons are short records of the content, reviewed', () {
    for (final id in tasbihButtonIds) {
      final dhikr = devContent.byId(id);
      expect(dhikr, isNotNull, reason: id);
      expect(dhikr!.reviewed, isTrue, reason: id);
      expect(normalizeForSearch(dhikr.text).length, lessThan(40), reason: id);
    }
  });

  testWidgets('each dhikr keeps its own count and rounds go on', (
    tester,
  ) async {
    final app = TestApp();
    await app.db.writeValue(
      'tasbih',
      '{"count":0,"counts":{"${tasbihButtonIds[0]}":32},"day":"2026-03-10"}',
    );
    await _open(tester, app, AppRoutes.tasbih);
    Future<void> press(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    final first = find.byKey(ValueKey('tasbih-${tasbihButtonIds[0]}'));
    final second = find.byKey(ValueKey('tasbih-${tasbihButtonIds[1]}'));
    await press(first);
    await press(_counter);
    expect(app.platform.buzzes.last, isTrue);
    expect(find.text('كملت الدورة ١ · المجموع ٣٣'), findsOneWidget);
    await press(_counter);
    expect(app.platform.buzzes.last, isFalse);
    expect(find.text('الدورة ٢ · المجموع ٣٤'), findsOneWidget);

    await press(second);
    await press(_counter);
    expect(find.text('الدورة ١ · المجموع ١'), findsOneWidget);
    await press(first);
    expect(find.text('الدورة ٢ · المجموع ٣٤'), findsOneWidget);

    await press(find.text('ابدأ من جديد'));
    expect(find.text('دوس على السبحة وابدأ'), findsOneWidget);
    // Today's count of the dhikr stays on its button.
    expect(
      find.descendant(of: first, matching: find.text('النهارده: ٣٤')),
      findsOneWidget,
    );
    await press(find.text('تراجع'));
    expect(find.text('الدورة ٢ · المجموع ٣٤'), findsOneWidget);
    expect(await app.db.select(app.db.tasbihEntries).get(), isEmpty);
    await press(find.text('تراجع'));
    expect(find.text('كملت الدورة ١ · المجموع ٣٣'), findsOneWidget);
  });

  testWidgets('a new day starts from zero and logs what was left', (
    tester,
  ) async {
    final app = TestApp();
    await app.db.writeValue(
      'tasbih',
      '{"count":5,"counts":{"":5},"done":{"":9},"day":"2026-03-08",'
          '"at":"2026-03-08T21:00:00.000"}',
    );
    await _open(tester, app, AppRoutes.tasbih);
    expect(find.text('دوس على السبحة وابدأ'), findsOneWidget);
    final entry = await app.db.select(app.db.tasbihEntries).getSingle();
    expect((entry.count, entry.finishedAt.day), (5, 8));
  });

  testWidgets('the volume keys count on this tab only, when asked', (
    tester,
  ) async {
    final app = TestApp(
      settings: const AppSettings(onboarded: true, volumeCount: true),
    );
    await _open(tester, app, AppRoutes.tasbih);
    expect(app.platform.capturing, isTrue);
    app.platform.onVolumeKey!();
    await tester.pumpAndSettle();
    expect(find.text('الدورة ١ · المجموع ١'), findsOneWidget);

    ProviderScope.containerOf(tester.element(find.byType(NavigationBar)))
        .read(routerProvider)
        .go(AppRoutes.home);
    await tester.pumpAndSettle();
    expect(app.platform.capturing, isFalse);
    expect(app.platform.onVolumeKey, isNull);
  });

  testWidgets('stored tasbih states, old and with a missing dhikr', (
    tester,
  ) async {
    for (final stored in [
      '{"count":7,"target":10}',
      '{"count":7,"target":10,"dhikr":"gone"}',
    ]) {
      final app = TestApp();
      await app.db.writeValue('tasbih', stored);
      await _open(tester, app, AppRoutes.tasbih);
      expect(find.text('٧'), findsOneWidget);
      expect(find.byType(DhikrText), findsNothing);
      expect(tester.takeException(), isNull);
      await app.kill(tester);
    }
  });

  testWidgets('the log is grouped by day with totals', (tester) async {
    final app = TestApp();
    await app.db.addTasbih(DateTime(2026, 3, 9, 12), 33, null);
    await app.db.addTasbih(DateTime(2026, 3, 10, 7), 10, null);
    await app.db.addTasbih(DateTime(2026, 3, 10, 7, 30), 5, 5);
    await _open(tester, app, AppRoutes.tasbih);
    await tester.tap(find.byTooltip('السجل'));
    await tester.pumpAndSettle();
    expect(find.text('النهارده: ١٥'), findsOneWidget);
    expect(find.text('المجموع: ١٥'), findsOneWidget);
    expect(find.text('المجموع: ٣٣'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('امسح السجل'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('امسح السجل'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('امسح السجل').last);
    await tester.pumpAndSettle();
    expect(await app.db.select(app.db.tasbihEntries).get(), isEmpty);
    expect(find.text('النهارده: ٠'), findsOneWidget);
  });

  testWidgets('library filters', (tester) async {
    tester.view.physicalSize = const Size(412, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _open(tester, TestApp(), AppRoutes.library);
    final chapter = find.text('داخل الصلاة');
    final wird = find.text('أذكار المساء');
    expect(chapter, findsOneWidget);
    expect(wird, findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'يومية'));
    await tester.pumpAndSettle();
    expect(chapter, findsNothing);
    expect(wird, findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'مواقف'));
    await tester.pumpAndSettle();
    expect(chapter, findsOneWidget);
    expect(wird, findsNothing);

    // The favorites are behind the saved button, not a filter too.
    expect(find.widgetWithText(ChoiceChip, 'المفضلة'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'مواقف'));
    await tester.pumpAndSettle();
    await tester.tap(chapter);
    await tester.pumpAndSettle();
    expect(find.byType(ChapterScreen), findsOneWidget);
    expect(find.byType(DhikrTile), findsWidgets);
  });

  testWidgets('the empty memorization leads to the library', (tester) async {
    await _open(tester, TestApp(), AppRoutes.memorize);
    expect(find.textContaining('«احفظه»'), findsOneWidget);
    await tester.tap(find.text('اختار ذكر'));
    await tester.pumpAndSettle();
    expect(find.byType(LibraryScreen), findsOneWidget);
  });

  testWidgets('the saved button opens favorites and the memorization', (
    tester,
  ) async {
    final app = TestApp();
    final dhikr = devContent.of(WirdKind.morning).first;
    await app.db.setFavorite(dhikr.id, app.now, on: true);
    await _open(tester, app, AppRoutes.library);
    await tester.tap(find.text('المحفوظة'));
    await tester.pumpAndSettle();
    expect(find.byType(SavedScreen), findsOneWidget);
    expect(find.byType(DhikrTile), findsOneWidget);
    await tester.tap(find.text('الحفظ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('«احفظه»'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(LibraryScreen), findsOneWidget);
    expect(find.byType(SavedScreen), findsNothing);
  });

  testWidgets('no favorites yet leads to choosing a dhikr', (tester) async {
    await _open(tester, TestApp(), AppRoutes.saved);
    expect(find.byType(EmptyNote), findsOneWidget);
    await tester.tap(find.text('اختار ذكر'));
    await tester.pumpAndSettle();
    expect(find.byType(LibraryScreen), findsOneWidget);
  });

  testWidgets('a link with nothing beneath it goes back to the library', (
    tester,
  ) async {
    await _open(tester, TestApp(), AppRoutes.memorize);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LibraryScreen), findsOneWidget);
  });

  testWidgets('due reviews are marked on the saved button', (tester) async {
    final semantics = tester.ensureSemantics();
    final app = TestApp();
    await app.db.saveMemoCard(
      devContent.adhkar.first.id,
      0,
      dayKey(DateTime(2026, 3, 10)),
    );
    await _open(tester, app, AppRoutes.library);
    expect(
      find.descendant(of: find.byType(Badge), matching: find.text('١')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('المحفوظة.*١ للمراجعة', dotAll: true)),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('senior mode shows only favorites and no badge', (tester) async {
    final app = TestApp(
      settings: const AppSettings(onboarded: true, seniorMode: true),
    );
    await _open(tester, app, AppRoutes.saved);
    expect(find.text('الحفظ'), findsNothing);
  });

  testWidgets('review progress is read out', (tester) async {
    final semantics = tester.ensureSemantics();
    final app = TestApp();
    await app.db.saveMemoCard(
      devContent.adhkar.first.id,
      2,
      dayKey(DateTime(2026, 3, 10)),
    );
    await _open(tester, app, AppRoutes.memorize);
    expect(
      find.bySemanticsLabel(RegExp('مراجعات سهلة ورا بعض: ٢ من ٥')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('a long preset and the sheets fit a small phone', (tester) async {
    useSmallScreen(tester, textScale: 2);
    final Dhikr long = _presets.reduce(
      (a, b) => a.text.length > b.text.length ? a : b,
    );
    final app = TestApp();
    await app.db.writeValue(
      'tasbih',
      '{"count":99999,"target":100000,"dhikr":"${long.id}"}',
    );
    await app.db.addTasbih(app.now, 100000, 100000);
    await _open(tester, app, AppRoutes.tasbih);
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('شيل الذكر'), findsOneWidget);
    await tester.tap(find.byType(OutlinedButton));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tapAt(const Offset(10, 4));
    await tester.pumpAndSettle();
    for (final sheet in ['السجل', 'أذكار جاهزة']) {
      await tester.tap(find.byTooltip(sheet));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(10, 4));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
    }
  });
}
