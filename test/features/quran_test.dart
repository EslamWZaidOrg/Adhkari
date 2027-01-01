import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_follow.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/quran/quran_home_card.dart';
import 'package:adhkari/features/quran/quran_reader_screen.dart';
import 'package:adhkari/features/quran/surah_view.dart';
import 'package:adhkari/features/quran/verse_actions.dart';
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
    tester.state<SurahViewState>(find.byType(SurahView)).topVerse();

Future<VerseRef?> _place(TestApp app) async =>
    QuranPlace.decode(await app.db.readValue(QuranPlace.storageKey))?.ref;

Future<void> _tapVerse(WidgetTester tester, VerseRef ref) async {
  await tester.tapOnText(find.textRange.ofSubstring(testQuran.verse(ref)));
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
    final app = TestApp();
    await app.pump(tester);
    await _go(tester, AppRoutes.quranRead(const VerseRef(2, 200)));
    expect(_top(tester), 200);
    expect(await _place(app), const VerseRef(2, 200));
    // Only what is near is built.
    final built = find.byType(RichText).evaluate().length;
    expect(built, lessThan(40));
  });

  for (final byVerse in [false, true]) {
    testWidgets('keeps the verse that scrolling rests on, by verse $byVerse', (
      tester,
    ) async {
      final app = TestApp(
        settings: AppSettings(onboarded: true, quranByVerse: byVerse),
      );
      await app.pump(tester);
      await _go(tester, AppRoutes.quranRead(const VerseRef(2, 50)));
      await tester.drag(find.byType(SurahView), const Offset(0, -1500));
      await tester.pumpAndSettle();
      final later = _top(tester)!;
      expect(later, greaterThan(50));
      expect(await _place(app), VerseRef(2, later));

      // Upwards, past where it was opened.
      await tester.drag(find.byType(SurahView), const Offset(0, 2500));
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

  testWidgets('a new text size keeps the verse', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await _go(tester, AppRoutes.quranRead(const VerseRef(2, 100)));
    await tester.tap(find.byTooltip('إعدادات القراءة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('كل آية في سطر'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(_top(tester), 100);
  });

  testWidgets('moves between surahs', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await _go(tester, AppRoutes.quranRead(const VerseRef(112, 1)));
    await tester.tap(find.text('السورة اللي بعدها'));
    await tester.pumpAndSettle();
    expect(await _place(app), const VerseRef(113, 1));
    await tester.tap(find.text('السورة اللي قبلها'));
    await tester.pumpAndSettle();
    expect(await _place(app), const VerseRef(112, 1));
    // The basmala is above the surah, and not in its first verse.
    expect(find.text(testQuran.surah(112).bismillah!), findsOneWidget);
  });

  testWidgets('follows a verse along, across surahs', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await _go(tester, AppRoutes.quranRead(const VerseRef(2, 1)));
    final follow = ProviderScope.containerOf(
      tester.element(find.byType(SurahView)),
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
    expect(find.text('صفحة ٤ · الجزء ١'), findsOneWidget);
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
    await tester.tap(find.text('أخضر'));
    await tester.pumpAndSettle();
    var marks = await app.db.select(app.db.quranBookmarks).get();
    expect((marks.single.ayah, marks.single.color), (2, 1));

    await tester.tap(find.text('انسخ الآية'));
    await tester.pumpAndSettle();
    expect(copied, startsWith(testQuran.verse(ref)));
    expect(copied, contains('سورة الإخلاص - آية ٢'));
    await tester.tap(find.text('ابعت الآية'));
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
    expect(await _place(app), ref);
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
    expect(await _place(app), found.first);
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

  testWidgets('the home screen offers the Quran, then the way back', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    final list = find.byType(Scrollable).first;
    expect(find.text('كمّل قراءة القرآن'), findsNothing);
    await tester.scrollUntilVisible(find.text('أيامك'), 300, scrollable: list);
    expect(
      find.descendant(of: find.byType(ListView), matching: find.text('القرآن')),
      findsOneWidget,
    );

    await saveQuranPlace(
      app.db,
      QuranPlace(const VerseRef(18, 10), testQuran.surah(18).name),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(ListView), matching: find.text('القرآن')),
      findsNothing,
    );
    await tester.scrollUntilVisible(
      find.text('كمّل قراءة القرآن'),
      -300,
      scrollable: list,
    );
    expect(find.text('سورة الكهف · آية ١٠'), findsOneWidget);
    await tester.tap(find.byType(QuranHomeCard));
    await tester.pumpAndSettle();
    expect(_top(tester), 10);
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
