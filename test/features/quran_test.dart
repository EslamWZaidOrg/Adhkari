import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_follow.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/quran/quran_home_card.dart';
import 'package:adhkari/features/quran/quran_pages.dart';
import 'package:adhkari/features/quran/quran_reader_screen.dart';
import 'package:adhkari/features/quran/quran_scroll.dart';
import 'package:adhkari/features/quran/verse_actions.dart';
import 'package:adhkari/features/quran/verse_paragraph.dart';
import 'package:adhkari/features/season/open_surah.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

Future<void> _go(WidgetTester tester, String route) async {
  ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
      .read(routerProvider)
      .go(route);
  await tester.pumpAndSettle();
}

Finder _tab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

int? _top(WidgetTester tester) =>
    tester.state<QuranScrollState>(find.byType(QuranScroll)).visible()?.$1.ayah;

const _flow = AppSettings(onboarded: true, quranLayout: QuranLayout.flow);

/// Turns to the next page of the book, which lies to the left.
Future<void> _turn(WidgetTester tester, {int pages = 1}) async {
  for (var i = 0; i < pages.abs(); i++) {
    await tester.fling(
      find.byType(QuranPages),
      Offset(pages > 0 ? 300 : -300, 0),
      1000,
    );
    await tester.pumpAndSettle();
  }
}

/// The page that is shown, by the number at its foot.
Finder _page(int page) => find.byWidgetPredicate(
  (w) =>
      w is Text &&
      w.semanticsLabel == 'صفحة ${const AppSettings().number(page)}',
);

Future<List<(int, int)>> _read(TestApp app) async => [
  for (final row in await app.db.select(app.db.quranReadingDays).get())
    (row.fromIndex, row.toIndex),
];

Future<VerseRef?> _place(TestApp app) async =>
    QuranPlace.decode(await app.db.readValue(QuranPlace.storageKey))?.ref;

Future<void> _tapVerse(WidgetTester tester, VerseRef ref) async {
  final text = find.textRange.ofSubstring(testQuran.verse(ref));
  if (find.byType(QuranPages).evaluate().isEmpty) {
    await tester.tapOnText(text);
  } else {
    // On a page a tap hides the bars: a verse is held.
    final found = text.evaluate().single;
    final box = found.renderObject
        .getBoxesForSelection(
          TextSelection(
            baseOffset: found.textRange.start,
            extentOffset: found.textRange.end,
          ),
        )
        .first
        .toRect();
    await tester.longPressAt(found.renderObject.localToGlobal(box.center));
  }
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('starts from the tab, then continues where it stopped', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    await tester.tap(_tab('القرآن'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ القراءة'));
    await tester.pumpAndSettle();
    expect(find.byType(QuranReaderScreen), findsOneWidget);
    expect(app.platform.screenOn, isTrue);
    expect(await _place(app), const VerseRef(1, 1));

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(app.platform.screenOn, isFalse);
    expect(find.text('كمّل القراءة'), findsOneWidget);
    expect(find.text('ابدأ القراءة'), findsNothing);
  });

  testWidgets('opens at the exact verse deep in a long surah', (tester) async {
    final app = TestApp(settings: _flow);
    await app.pump(tester);
    await _go(tester, AppRoutes.quranRead(const VerseRef(2, 200)));
    expect(_top(tester), 200);
    expect(await _place(app), const VerseRef(2, 200));
    // Only what is near is built.
    final built = find.byType(RichText).evaluate().length;
    expect(built, lessThan(40));
  });

  for (final layout in [QuranLayout.flow, QuranLayout.verses]) {
    testWidgets('keeps the verse that scrolling rests on, ${layout.name}', (
      tester,
    ) async {
      final app = TestApp(
        settings: AppSettings(onboarded: true, quranLayout: layout),
      );
      await app.pump(tester);
      await _go(tester, AppRoutes.quranRead(const VerseRef(2, 50)));
      await tester.drag(find.byType(QuranScroll), const Offset(0, -1500));
      await tester.pumpAndSettle();
      final later = _top(tester)!;
      expect(later, greaterThan(50));
      expect(await _place(app), VerseRef(2, later));

      // Upwards, past where it was opened.
      await tester.drag(find.byType(QuranScroll), const Offset(0, 2500));
      await tester.pumpAndSettle();
      final earlier = _top(tester)!;
      expect(earlier, lessThan(50));
      expect(await _place(app), VerseRef(2, earlier));

      // A new start of the app returns there, and stays there.
      await app.kill(tester);
      await app.pump(tester);
      await _go(tester, AppRoutes.quranRead(VerseRef(2, earlier)));
      expect(_top(tester), earlier);
      expect(await _place(app), VerseRef(2, earlier));
    });
  }

  testWidgets('a surah from the middle of a page opens at its start', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    final meta = testQuran.meta!;
    // The first surah that shares its page with the end of the one before it.
    final surah = [for (var n = 2; n <= 114; n++) n].firstWhere(
      (n) => testQuran.runsOfPage(meta.pageOf(VerseRef(n, 1))).first.surah != n,
    );
    final opened = VerseRef(surah, 1);
    await _go(tester, AppRoutes.quranRead(opened));

    final heading = find.byWidgetPredicate(
      (w) => w is SurahHeading && w.surah.number == surah,
    );
    final link = find.textContaining('اللي قبلها');
    final view = tester.getRect(find.byType(QuranPages));
    // Nothing but the quiet link stands above the name of the surah.
    expect(tester.getRect(link).top, lessThan(view.top + 120));
    expect(tester.getRect(heading).top, lessThan(view.top + 200));
    expect(_page(meta.pageOf(opened)), findsOneWidget);
    expect(await _place(app), opened);

    final before = testQuran.runsOfPage(meta.pageOf(opened)).first.surah;
    await tester.tap(link);
    await tester.pumpAndSettle();
    final text = find.byWidgetPredicate(
      (w) => w is VerseParagraph && w.run.surah == before,
    );
    expect(text.hitTestable(), findsWidgets);
    expect(await _place(app), opened);
  });

  testWidgets('says once how a verse is reached', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await _go(tester, AppRoutes.quranRead(const VerseRef(1, 1)));
    expect(find.textContaining('تسمعها أو تفسّرها'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await _go(tester, AppRoutes.quranRead(const VerseRef(1, 1)));
    expect(find.textContaining('تسمعها أو تفسّرها'), findsNothing);
  });

  testWidgets('another layout keeps the verse', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await _go(tester, AppRoutes.quranRead(const VerseRef(2, 100)));
    expect(find.byType(QuranPages), findsOneWidget);
    for (final name in ['آية آية', 'متصل']) {
      await tester.tap(find.byTooltip('إعدادات القراءة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      expect(_top(tester), 100);
    }
  });

  testWidgets('turns pages like a book, across surahs', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    final meta = testQuran.meta!;
    await _go(tester, AppRoutes.quranRead(const VerseRef(112, 1)));
    expect(_page(604), findsWidgets);
    // The three last surahs share the last page, each under its heading.
    for (final surah in [112, 113, 114]) {
      expect(find.text(testQuran.surah(surah).bismillah!), findsWidgets);
    }
    await _turn(tester, pages: -1);
    final first = meta.pageStarts[602];
    expect(_page(603), findsWidgets);
    expect(await _place(app), first);
    await _turn(tester);
    expect(await _place(app), meta.pageStarts[603]);
    // Nothing lies after the last page.
    await _turn(tester);
    expect(_page(604), findsWidgets);
  });

  testWidgets('a tap on the page hides the bars', (tester) async {
    final app = TestApp();
    // A status bar and a bar of gestures.
    const taken = FakeViewPadding(top: 72, bottom: 48);
    tester.view.padding = taken;
    tester.view.viewPadding = taken;
    addTearDown(tester.view.reset);
    await app.pump(tester);
    await _go(tester, AppRoutes.quranRead(const VerseRef(2, 100)));
    final at = tester.getCenter(find.byType(QuranPages));
    Offset text() => tester.getTopLeft(find.byType(VerseParagraph).first);
    final before = text();
    // The text starts under the app bar.
    expect(
      before.dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.byType(AppBar)).dy),
    );
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(find.byType(AppBar), findsNothing);
    expect(find.text('دوس مطوّل على آية لخياراتها'), findsNothing);
    // The page does not move under the bars.
    expect(text(), before);
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(find.byType(AppBar), findsOneWidget);
  });

  for (final layout in [QuranLayout.pages, QuranLayout.flow]) {
    testWidgets('a looked up verse does not take the place, ${layout.name}', (
      tester,
    ) async {
      final app = TestApp(
        settings: AppSettings(onboarded: true, quranLayout: layout),
      );
      await app.pump(tester);
      const home = VerseRef(2, 10);
      const found = VerseRef(18, 10);
      Future<void> keep() =>
          saveQuranPlace(app.db, QuranPlace(home, testQuran.surah(2).name));
      Future<void> open() async {
        await _go(tester, AppRoutes.quran);
        await _go(tester, AppRoutes.quranRead(found, visit: true));
      }

      await keep();
      await open();
      expect(await _place(app), home);
      expect(find.textContaining('ارجع لمكانك'), findsOneWidget);
      await tester.tap(find.textContaining('ارجع لمكانك'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ارجع لمكانك'), findsNothing);
      expect(await _place(app), home);

      // Staying makes it the place; the way back is still offered.
      await open();
      await tester.pump(const Duration(seconds: 16));
      await tester.pumpAndSettle();
      expect(await _place(app), found);
      expect(find.textContaining('ارجع لمكانك'), findsOneWidget);

      // So does reading on.
      await keep();
      await open();
      if (layout == QuranLayout.pages) {
        await _turn(tester);
      } else {
        await tester.drag(find.byType(QuranScroll), const Offset(0, -900));
        await tester.pumpAndSettle();
      }
      final now = await _place(app);
      expect((now!.surah, now.ayah > home.ayah), (18, true));
    });
  }

  testWidgets('counts what was open long enough to be read', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    final starts = testQuran.meta!.pageStarts;
    await _go(tester, AppRoutes.quranRead(starts[9]));
    // Flipping through.
    await _turn(tester, pages: 3);
    expect(await _read(app), isEmpty);
    app.now = app.now.add(const Duration(minutes: 5));
    await _turn(tester);
    final from = testQuran.indexOf(starts[12]);
    expect(await _read(app), [(from, testQuran.indexOf(starts[13]) - 1)]);
    // Leaving counts the page that was read last, into the same day.
    app.now = app.now.add(const Duration(minutes: 5));
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    final row = (await app.db.select(app.db.quranReadingDays).get()).single;
    final to = testQuran.indexOf(starts[14]) - 1;
    expect((row.fromIndex, row.toIndex, row.verses), (from, to, to - from + 1));
  });

  testWidgets('opens the tafsir of a verse and of its neighbors', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    const home = VerseRef(112, 1);
    await _go(tester, AppRoutes.quranRead(home));
    await _tapVerse(tester, const VerseRef(112, 4));
    await tester.tap(find.text('تفسير'));
    await tester.pumpAndSettle();
    expect(find.byType(VerseSheet), findsNothing);
    expect(find.text('الإخلاص، آية ٤'), findsOneWidget);
    await tester.tap(find.byTooltip('الآية اللي بعدها'));
    await tester.pumpAndSettle();
    // On into the next surah; the place waits.
    expect(find.text('الفلق، آية ١'), findsOneWidget);
    expect(await _place(app), home);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.textContaining('ارجع لمكانك'), findsOneWidget);
  });

  testWidgets('the season card opens a surah', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    final context = tester.element(find.byType(Navigator).first);
    ProviderScope.containerOf(context).read(openSurahProvider)!(context, 18);
    await tester.pumpAndSettle();
    expect(await _place(app), const VerseRef(18, 1));
  });

  for (final layout in QuranLayout.values) {
    testWidgets('follows a verse along, across surahs, ${layout.name}', (
      tester,
    ) async {
      final app = TestApp(
        settings: AppSettings(onboarded: true, quranLayout: layout),
      );
      await app.pump(tester);
      await _go(tester, AppRoutes.quranRead(const VerseRef(2, 1)));
      final follow = ProviderScope.containerOf(
        tester.element(find.byType(QuranReaderScreen)),
      ).read(followedVerseProvider.notifier);
      for (final verse in const [
        VerseRef(2, 2),
        VerseRef(2, 12),
        VerseRef(2, 200),
        VerseRef(3, 5),
      ]) {
        follow.follow(verse);
        await tester.pumpAndSettle();
        // In view: it can be tapped.
        await _tapVerse(tester, verse);
        expect(
          tester.widget<VerseSheet>(find.byType(VerseSheet)).verse.ref,
          verse,
        );
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
      }
      follow.follow(null);
      await tester.pumpAndSettle();
    });
  }

  for (final layout in QuranLayout.values) {
    testWidgets('one who reads elsewhere is not pulled back, ${layout.name}', (
      tester,
    ) async {
      final app = TestApp(
        settings: AppSettings(onboarded: true, quranLayout: layout),
      );
      await app.pump(tester);
      final follow = ProviderScope.containerOf(
        tester.element(find.byType(Navigator).first),
      ).read(followedVerseProvider.notifier);
      follow.follow(const VerseRef(112, 1));
      await _go(tester, AppRoutes.quranRead(const VerseRef(2, 1)));
      follow.follow(const VerseRef(112, 2));
      await tester.pumpAndSettle();
      expect(await _place(app), const VerseRef(2, 1));
    });
  }

  testWidgets('goes to a page of the mushaf', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await _go(tester, AppRoutes.quranRead(const VerseRef(1, 1)));
    await tester.tap(find.byTooltip('روح لصفحة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '700');
    await tester.tap(find.text('روح'));
    await tester.pumpAndSettle();
    // The hint and, now, the error.
    expect(find.text('رقم من 1 لـ ٦٠٤'), findsWidgets);
    expect(find.byType(QuranReaderScreen), findsOneWidget);
    await tester.enterText(find.byType(TextField), '٤');
    await tester.tap(find.text('روح'));
    await tester.pumpAndSettle();
    expect(await _place(app), testQuran.meta!.pageStarts[3]);
    expect(_page(4), findsWidgets);
  });

  testWidgets('bookmarks, copies and shares a verse', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    final app = TestApp();
    await app.pump(tester);
    const ref = VerseRef(112, 2);
    await _go(tester, AppRoutes.quranRead(const VerseRef(112, 1)));
    await _tapVerse(tester, ref);
    expect(find.byType(VerseSheet), findsOneWidget);
    // What is done most is on one line.
    final line = [
      for (final label in ['استمع', 'تفسير', 'مشاركة', 'نسخ', 'علامة'])
        tester.getCenter(find.text(label)).dy,
    ];
    expect(line.toSet(), hasLength(1));
    expect(find.text('أخضر'), findsNothing);
    await tester.tap(find.text('علامة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أخضر'));
    await tester.pumpAndSettle();
    var marks = await app.db.select(app.db.quranBookmarks).get();
    expect((marks.single.ayah, marks.single.color), (2, 1));

    await tester.tap(find.text('نسخ'));
    await tester.pumpAndSettle();
    expect(copied, startsWith(testQuran.verse(ref)));
    expect(copied, contains('سورة الإخلاص - آية ٢'));
    await tester.tap(find.text('مشاركة'));
    await tester.pumpAndSettle();
    expect(app.platform.shared, copied);

    // The same color takes it off, another puts it back.
    await tester.tap(find.text('أخضر'));
    await tester.pumpAndSettle();
    expect(await app.db.select(app.db.quranBookmarks).get(), isEmpty);
    await tester.tap(find.text('أزرق'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await _go(tester, AppRoutes.quran);
    await tester.tap(find.text('العلامات'));
    await tester.pumpAndSettle();
    expect(find.text('علامة بلون أزرق'), findsOneWidget);
    await tester.tap(find.text('سورة الإخلاص · آية ٢'));
    await tester.pumpAndSettle();
    // Only looked up: the place stays, with the way back to it.
    expect(await _place(app), const VerseRef(112, 1));
    expect(find.textContaining('ارجع لمكانك'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('شيل العلامة'));
    await tester.pumpAndSettle();
    marks = await app.db.select(app.db.quranBookmarks).get();
    expect(marks, isEmpty);
    expect(find.textContaining('لسه مفيش علامات'), findsOneWidget);
  });

  testWidgets('searches words, references and surahs', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await _go(tester, AppRoutes.quran);
    await tester.enterText(find.byType(TextField), '2:255');
    await tester.pumpAndSettle();
    await tester.tap(find.text('روح للآية'));
    await tester.pumpAndSettle();
    expect(await _place(app), const VerseRef(2, 255));
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'الأفئدة');
    await tester.pumpAndSettle();
    final found = testQuranSearch.find('الأفئدة').verses;
    expect(found, isNotEmpty);
    expect(find.text(testQuran.verse(found.first)), findsOneWidget);
    await tester.tap(find.text(testQuran.verse(found.first)));
    await tester.pumpAndSettle();
    expect(find.byType(QuranReaderScreen), findsOneWidget);
    // A result is only looked up; the verse asked for before stays.
    expect(await _place(app), const VerseRef(2, 255));
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'الكهف');
    await tester.pumpAndSettle();
    expect(find.text('١٨. الكهف'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.textContaining('مفيش نتايج'), findsOneWidget);
  });

  testWidgets('lists the juz with their quarters', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await _go(tester, AppRoutes.quran);
    await tester.tap(find.text('الأجزاء'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byTooltip('أرباع الأحزاب').first,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('أرباع الأحزاب').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('ربع الحزب ١'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ربع الحزب ١'));
    await tester.pumpAndSettle();
    expect(await _place(app), testQuran.meta!.quarterStarts[1]);
  });

  testWidgets('the home screen leads back to the Quran once it was read', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    final list = find.byType(Scrollable).first;
    expect(find.text('كمّل قراءة القرآن'), findsNothing);
    await tester.scrollUntilVisible(find.text('أيامك'), 300, scrollable: list);
    // Before that the tab is the one way: no second one in the list.
    expect(
      find.descendant(of: find.byType(ListView), matching: find.text('القرآن')),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('القرآن'),
      ),
      findsOneWidget,
    );

    await saveQuranPlace(
      app.db,
      QuranPlace(const VerseRef(18, 10), testQuran.surah(18).name),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('كمّل قراءة القرآن'),
      -300,
      scrollable: list,
    );
    expect(find.text('سورة الكهف · آية ١٠'), findsOneWidget);
    await tester.tap(find.byType(QuranHomeCard));
    await tester.pumpAndSettle();
    expect(_page(testQuran.meta!.pageOf(const VerseRef(18, 10))), findsWidgets);
  });

  for (final language in AppLanguage.values) {
    testWidgets('fits a small phone at 200% text, ${language.name}', (
      tester,
    ) async {
      useSmallScreen(tester, textScale: 2);
      final arabic = language == AppLanguage.arabic;
      final app = TestApp(
        settings: AppSettings(onboarded: true, language: language),
      );
      await app.db.setQuranBookmark(2, 1, color: 3, now: DateTime(2026));
      await app.pump(tester);
      await _go(tester, AppRoutes.quran);
      expect(tester.takeException(), isNull);
      // Not the one inside the search field.
      final scrollable = find
          .descendant(
            of: find.byType(CustomScrollView).hitTestable(),
            matching: find.byType(Scrollable),
          )
          .first;
      for (final segment
          in arabic ? ['الأجزاء', 'العلامات'] : ['Juz', 'Bookmarks']) {
        tester.state<ScrollableState>(scrollable).position.jumpTo(0);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text(segment),
          100,
          scrollable: scrollable,
        );
        await tester.ensureVisible(find.text(segment));
        await tester.pumpAndSettle();
        await tester.tap(find.text(segment));
        await tester.pumpAndSettle();
        await tester.drag(scrollable, const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: segment);
      }

      await _go(tester, AppRoutes.quranRead(const VerseRef(2, 3)));
      expect(tester.takeException(), isNull);
      Future<void> close() async {
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
      }

      await tester.tap(find.byTooltip(arabic ? 'روح لصفحة' : 'Go to page'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close();
      await tester.tap(
        find.byTooltip(arabic ? 'إعدادات القراءة' : 'Reading options'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close();
      await _tapVerse(tester, const VerseRef(2, 3));
      expect(find.byType(VerseSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
