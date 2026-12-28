import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

// Placeholder words only. Real religious text never belongs in tests.
Dhikr dhikr(
  List<String> categories, {
  List<Map<String, Object>> refs = const [],
}) => Dhikr.fromJson({
  'id': 'a',
  'categories': categories,
  'order': 1,
  'text': 'قلم',
  'quran_refs': refs,
  'repeat': 1,
});

Future<void> _open(WidgetTester tester, String route) async {
  await TestApp().pump(tester);
  ProviderScope.containerOf(tester.element(find.byType(NavigationBar)))
      .read(routerProvider)
      .push(route)
      .ignore();
  await tester.pumpAndSettle();
}

void _virtueOnScreen() {
  final ar = lookupAppLocalizations(const Locale('ar'));
  final best = devContent.inChapter(Chapter.best);
  final quoted = best.firstWhere(
    (d) => d.virtue == null && d.virtueQuote != null,
  );
  Finder virtue(Dhikr d) => find.descendant(
    of: find.byType(DhikrVirtue),
    matching: find.text(d.shownVirtue!),
  );

  group('the virtue', () {
    setUpAll(loadAppFonts);

    testWidgets('follows the text of a single dhikr', (tester) async {
      useSmallScreen(tester, textScale: 2);
      await _open(tester, AppRoutes.dhikr(quoted.id, chapter: Chapter.best));
      expect(find.text(ar.virtueLabel), findsOneWidget);
      await tester.ensureVisible(virtue(quoted));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(virtue(quoted)).dy,
        greaterThan(tester.getTopLeft(find.byType(DhikrText)).dy),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('is cut to three lines on the cards of the best chapter', (
      tester,
    ) async {
      useSmallScreen(tester, textScale: 2);
      await _open(tester, AppRoutes.chapter(Chapter.best));
      final tile = find.byWidgetPredicate(
        (w) => w is DhikrTile && w.dhikr.id == quoted.id,
      );
      await tester.scrollUntilVisible(
        tile,
        300,
        scrollable: find.byType(Scrollable).last,
        maxScrolls: 200,
      );
      final text = find.descendant(of: tile, matching: virtue(quoted));
      expect(tester.widget<Text>(text).maxLines, 3);
      expect(tester.takeException(), isNull);
    });

    testWidgets('is not on cards of other chapters', (tester) async {
      await _open(tester, AppRoutes.chapter(Chapter.istighfar));
      expect(find.byType(DhikrTile), findsWidgets);
      expect(find.byType(DhikrVirtue), findsNothing);
    });

    testWidgets('is kept off the page of a session', (tester) async {
      final first = devContent
          .of(WirdKind.afterPrayer)
          .firstWhere((d) => d.shownVirtue != null);
      await _open(
        tester,
        AppRoutes.session(WirdKind.afterPrayer, at: first.id),
      );
      expect(find.byType(DhikrText), findsWidgets);
      expect(find.byType(DhikrVirtue), findsNothing);
    });
  });
}

void main() {
  _virtueOnScreen();

  test('a quoted virtue is shown only where there is no other', () {
    Dhikr parse(Map<String, Object> fields) => Dhikr.fromJson({
      'id': 'a',
      'categories': ['best'],
      'order': 1,
      'text': 'قلم',
      'quran_refs': const <Object>[],
      'repeat': 1,
      ...fields,
    });
    expect(parse({'virtue_quote': 'باب'}).shownVirtue, 'باب');
    expect(parse({'virtue': 'ورق', 'virtue_quote': 'باب'}).shownVirtue, 'ورق');
    expect(parse({}).shownVirtue, isNull);
    expect(parse({}).chapters, {Chapter.best});
  });

  test('every chapter is found by its name in the content file and routes', () {
    for (final chapter in Chapter.values) {
      expect(Chapter.fromCategory(chapter.category), chapter);
      expect(Chapter.fromCategory(chapter.name), chapter);
    }
    expect(dhikr(['quran_duas']).chapters, {Chapter.quranDuas});
  });

  test('only short hadiths are not counted', () {
    expect(dhikr(['hadiths']).isCounted, isFalse);
    expect(dhikr(['hadiths']).kinds, isEmpty);
    expect(dhikr(['istighfar']).isCounted, isTrue);
  });

  test('a verse cut before its end takes no verse number', () {
    final d = dhikr(
      ['quran_duas'],
      refs: [
        {'surah_name': 's', 'from': 1, 'to': 2, 'cut_end': true},
      ],
    );
    expect(d.quranRefs.single.isPart, isTrue);
    expect(d.endsVerse(0), isTrue);
    expect(d.endsVerse(1), isFalse);
  });
}
