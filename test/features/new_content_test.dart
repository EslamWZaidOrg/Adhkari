import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/counter_button.dart';
import 'package:adhkari/features/dhikr/dhikr_actions.dart';
import 'package:adhkari/features/dhikr/dhikr_screen.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/dhikr/share_text.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/share/share_card.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

final _ar = lookupAppLocalizations(const Locale('ar'));
final _quran = devContent.inChapter(Chapter.quranDuas);
final _cut = _quran.firstWhere((d) => d.quranRefs.last.cutEnd);
final _startCut = _quran.firstWhere(
  (d) => d.quranRefs.first.cutStart && !d.quranRefs.last.cutEnd,
);
final _full = _quran.firstWhere((d) => !d.quranRefs.any((r) => r.isPart));
final _hadiths = devContent.inChapter(Chapter.hadiths);
const _verseSign = '\u06DD';

Future<void> _open(WidgetTester tester, TestApp app, String route) async {
  await app.pump(tester);
  ProviderScope.containerOf(tester.element(find.byType(NavigationBar)))
      .read(routerProvider)
      .push(route)
      .ignore();
  await tester.pumpAndSettle();
}

String _textOf(WidgetTester tester, Finder finder) => tester
    .widgetList<RichText>(
      find.descendant(of: finder, matching: find.byType(RichText)),
    )
    .map((t) => t.text.toPlainText())
    .join('\n');

Finder _tile(Dhikr d) =>
    find.byWidgetPredicate((w) => w is DhikrTile && w.dhikr.id == d.id);

Finder _shareOf(Finder of) =>
    find.descendant(of: of, matching: find.byType(ShareButton));

void main() {
  setUpAll(loadAppFonts);
  setUp(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
          ..physicalSize = const Size(412, 892)
          ..devicePixelRatio = 1;
    addTearDown(view.reset);
  });

  group('an excerpt of a verse', () {
    for (final (name, dhikr, part) in [
      ('cut at its end', _cut, true),
      ('cut at its start', _startCut, true),
      ('whole', _full, false),
    ]) {
      testWidgets('$name: page, text and picture', (tester) async {
        final ref = dhikr.quranRefs.single;
        // One sign after every verse that is shown to its end.
        final signs = ref.to - ref.from + 1 - (ref.cutEnd ? 1 : 0);
        int count(String text) => _verseSign.allMatches(text).length;
        await _open(tester, TestApp(), AppRoutes.dhikr(dhikr.id));
        final page = _textOf(tester, find.byType(DhikrText));
        expect(count(page), signs);
        final reference = _ar.verseReference(dhikr);
        expect(reference.contains(_ar.verseExcerpt), part);
        expect(find.text(reference), findsOneWidget);

        final text = shareTextFor(dhikr, _ar, const AppSettings());
        expect(text.contains(_ar.verseExcerpt), part);
        expect(text.split('\n').last, '${_ar.appTitle} · $tanzilCredit');

        await tester.tap(find.byTooltip(_ar.share));
        await tester.pumpAndSettle();
        final card = _textOf(
          tester,
          find.byKey(const ValueKey('sharePreviewCard')),
        );
        expect(count(card), signs);
        expect(card.contains(_ar.verseExcerpt), part);
        expect(card, contains(tanzilCredit));
        // The verses are named once.
        expect(card, isNot(contains('Tanzil.net\n$tanzilCredit')));
        expect(
          RegExp(dhikr.quranRefs.single.surahName)
              .allMatches(card.replaceAll(dhikr.text, '')),
          hasLength(1),
        );
      });
    }

    testWidgets('is marked in the documentation and on its card', (
      tester,
    ) async {
      await _open(tester, TestApp(), AppRoutes.chapter(Chapter.quranDuas));
      final first = _quran.first;
      expect(
        find.descendant(
          of: _tile(first),
          matching: find.text(_ar.verseReference(first)),
        ),
        findsOneWidget,
      );
      await _open(tester, TestApp(), AppRoutes.dhikr(_cut.id));
      await tester.tap(find.byTooltip(_ar.documentation));
      await tester.pumpAndSettle();
      expect(find.text(_ar.verseReference(_cut)), findsNWidgets(2));
    });
  });

  group('a short hadith', () {
    testWidgets('is read and shared, without a counter or memorizing', (
      tester,
    ) async {
      final app = TestApp();
      final dhikr = _hadiths.first;
      await _open(
        tester,
        app,
        AppRoutes.dhikr(dhikr.id, chapter: Chapter.hadiths),
      );
      expect(find.byType(CounterButton), findsNothing);
      expect(find.text(_ar.times(1, '1')), findsNothing);
      expect(find.text(_ar.addMemorize), findsNothing);
      expect(find.text(_ar.nextDhikr), findsNothing);
      expect(find.text(attributionOf(dhikr, source: dhikr.source)), findsOne);
      expect(find.byTooltip(_ar.share), findsNothing);
      expect(find.widgetWithText(FilledButton, _ar.share), findsOneWidget);

      await tester.tap(find.text(_ar.next));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, _ar.share));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ShareSheet>(find.byType(ShareSheet)).dhikr.id,
        _hadiths[1].id,
      );
      expect(find.text(_ar.shareHadithTitle), findsOneWidget);
      final card = tester.widget<ShareCard>(
        find.byKey(const ValueKey('sharePreviewCard')),
      );
      expect(card.data.repeatLabel, isNull);
      expect(card.data.site, hadeethEncCredit);

      Navigator.of(tester.element(find.byType(ShareSheet))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(_ar.documentation));
      await tester.pumpAndSettle();
      expect(find.text(_ar.addMemorize), findsNothing);
    });

    testWidgets('its card names who recorded it, not the times', (
      tester,
    ) async {
      await _open(tester, TestApp(), AppRoutes.chapter(Chapter.hadiths));
      final dhikr = _hadiths.first;
      expect(
        find.descendant(
          of: _tile(dhikr),
          matching: find.text(attributionOf(dhikr, source: dhikr.source)),
        ),
        findsOneWidget,
      );
      expect(find.text(_ar.times(1, '1')), findsNothing);
      final n = const AppSettings().number(_hadiths.length);
      expect(find.text(_ar.wirdSize(n)), findsNothing);
      expect(find.text(_ar.hadithCount(_hadiths.length, n)), findsOneWidget);
    });

    test('is counted as a hadith in both languages', () {
      expect(
        [
          for (final n in [1, 2, 3, 10, 11, 99, 100, 103, 110])
            _ar.hadithCount(n, '$n'),
        ],
        [
          'حديث واحد',
          'حديثين',
          '3 أحاديث',
          '10 أحاديث',
          '11 حديثًا',
          '99 حديثًا',
          '100 حديث',
          '103 أحاديث',
          '110 أحاديث',
        ],
      );
      final en = lookupAppLocalizations(const Locale('en'));
      expect(
        [en.hadithCount(1, '1'), en.hadithCount(2, '2')],
        ['1 hadith', '2 hadiths'],
      );
    });

    test('is never suggested for counting', () {
      expect(_hadiths.where((d) => d.isCounted), isEmpty);
      for (final kind in WirdKind.values) {
        expect(devContent.of(kind).every((d) => d.isCounted), isTrue);
      }
    });
  });

  group('sharing from a list', () {
    for (final (name, route, dhikr) in [
      ('a chapter', AppRoutes.chapter(Chapter.hadiths), _hadiths.first),
      (
        'a wird',
        AppRoutes.wird(WirdKind.morning),
        devContent.of(WirdKind.morning).first,
      ),
    ]) {
      testWidgets('from $name opens the sheet for that card', (tester) async {
        final app = TestApp();
        await _open(tester, app, route);
        final button = _shareOf(_tile(dhikr));
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(48));
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(
          tester.widget<ShareSheet>(find.byType(ShareSheet)).dhikr.id,
          dhikr.id,
        );
        expect(find.byType(DhikrScreen), findsNothing);
        expect(find.byType(CounterButton), findsNothing);
      });
    }

    testWidgets('the session shares the dhikr in view', (tester) async {
      await _open(tester, TestApp(), AppRoutes.session(WirdKind.morning));
      await tester.tap(find.byTooltip(_ar.share));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ShareSheet>(find.byType(ShareSheet)).dhikr.id,
        devContent.of(WirdKind.morning).first.id,
      );
    });
  });

  test('credits name where the text comes from', () {
    final hadith = _hadiths.first;
    final both = devContent.adhkar.firstWhere(
      (d) => d.isQuran && citesHadeethEnc(d),
    );
    final neither = devContent.adhkar.firstWhere(
      (d) => !d.isQuran && !citesHadeethEnc(d),
    );
    expect(creditsOf(_full), [tanzilCredit]);
    expect(creditsOf(hadith), [hadeethEncCredit]);
    expect(creditsOf(both), [tanzilCredit, hadeethEncCredit]);
    expect(creditsOf(neither), isEmpty);
    for (final d in [_full, hadith, both, neither]) {
      expect(
        shareCardData(d, const AppSettings()).site,
        creditsOf(d).isEmpty ? null : creditsOf(d).join(' · '),
      );
    }
    expect(attributionOf(_full, source: _full.source), isEmpty);
  });

  testWidgets('the library puts what is read and sent on first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 4000);
    await TestApp().pump(tester);
    await tester.tap(find.text(_ar.tabLibrary));
    await tester.pumpAndSettle();
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    final heading = top(_ar.shareableChapters);
    final others = top(_ar.chapters);
    expect(top(_ar.wirdSleep), lessThan(heading));
    for (final name in [
      _ar.chapterQuranDuas,
      _ar.chapterIstighfar,
      _ar.chapterDuas,
      _ar.chapterDhikr,
      _ar.chapterHadiths,
    ]) {
      expect(top(name), inExclusiveRange(heading, others), reason: name);
    }
    expect(top(_ar.chapterTravel), greaterThan(others));
  });

  testWidgets('a long chapter builds only the cards in view', (tester) async {
    expect(_hadiths.length, greaterThan(100));
    await _open(tester, TestApp(), AppRoutes.chapter(Chapter.hadiths));
    expect(
      find.byType(DhikrTile, skipOffstage: false).evaluate().length,
      lessThan(20),
    );
  });

  test('the search finds every record by its first words', () {
    for (final d in devContent.adhkar) {
      final query = d.words.take(3).join(' ');
      expect(devContent.search(query), contains(d), reason: d.id);
    }
  });

  for (final (language, mode, senior) in [
    (AppLanguage.arabic, ThemeMode.dark, false),
    (AppLanguage.english, ThemeMode.light, false),
    (AppLanguage.arabic, ThemeMode.light, true),
    (AppLanguage.english, ThemeMode.dark, true),
  ]) {
    testWidgets('fits a small screen with large text in ${language.name}, '
        '${mode.name}${senior ? ', senior' : ''}', (tester) async {
      useSmallScreen(tester, textScale: 2);
      final app = TestApp(
        settings: AppSettings(
          onboarded: true,
          language: language,
          themeMode: mode,
          seniorMode: senior,
        ),
      );
      await app.pump(tester);
      final router = ProviderScope.containerOf(
        tester.element(find.byType(NavigationBar)),
      ).read(routerProvider);
      for (final route in [
        AppRoutes.library,
        AppRoutes.chapter(Chapter.quranDuas),
        AppRoutes.chapter(Chapter.hadiths),
        AppRoutes.dhikr(_cut.id, chapter: Chapter.quranDuas),
        AppRoutes.dhikr(_hadiths.first.id, chapter: Chapter.hadiths),
        AppRoutes.wird(WirdKind.morning),
        for (final kind in WirdKind.values) AppRoutes.session(kind),
      ]) {
        router.go(AppRoutes.home);
        await tester.pumpAndSettle();
        router.push(route).ignore();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: route);
      }
    });
  }
}

extension on AppLocalizations {
  String verseReference(Dhikr d) {
    final r = d.quranRefs.single;
    final number = const AppSettings().number;
    final verses = r.from == r.to
        ? verseRef(r.surahName, number(r.from))
        : verseRangeRef(r.surahName, number(r.from), number(r.to));
    return r.isPart ? '$verses\u00A0· $verseExcerpt' : verses;
  }
}
