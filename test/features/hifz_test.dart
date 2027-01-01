import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/features/listen/recitation_controller.dart';
import 'package:adhkari/features/memorize/memorize_parts.dart';
import 'package:adhkari/features/memorize/memorize_test_screen.dart';
import 'package:adhkari/features/memorize/memorize_verses_screen.dart';
import 'package:adhkari/features/quran/quran_pages.dart';
import 'package:adhkari/features/quran/quran_reader_screen.dart';
import 'package:adhkari/features/quran/quran_time.dart';
import 'package:adhkari/features/quran/verse_actions.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

const _today = '2026-03-10';

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first));

Future<void> _open(WidgetTester tester, TestApp app, String route) async {
  await app.pump(tester);
  _container(tester).read(routerProvider).go(route);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  // Not awaited: its future is not always completed by the fake clock.
  Scrollable.ensureVisible(tester.element(finder)).ignore();
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Read with a plain query: a watched one stops the fake clock.
Future<List<QuranMemoCard>> _cards(TestApp app) =>
    app.db.select(app.db.quranMemoCards).get();

Future<QuranMemoCard> _card(TestApp app) async => (await _cards(app)).single;

/// The paragraph of the verses, when nothing is hidden.
Finder _paragraph(String verse) => find.byWidgetPredicate(
  (w) =>
      w is RichText &&
      w.text.toPlainText(includeSemanticsLabels: false).contains(verse),
);

void main() {
  setUpAll(loadAppFonts);

  testWidgets('from a verse to its review, verse by verse then joined', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final app = TestApp();
    await app.pump(tester);
    final context = tester.element(find.byType(NavigationBar));
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => VerseSheet(QuranVerse(testQuran, const VerseRef(112, 1))),
    ).ignore();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('احفظ من هنا'));
    expect(find.text('لآخر السورة'), findsNothing);
    await _tap(tester, find.widgetWithText(ActionChip, 'آية ٢'));
    expect(find.byType(MemorizeVersesScreen), findsOneWidget);
    expect((await _card(app)).dueDay, _today);

    final first = testQuran.verse(const VerseRef(112, 1));
    final second = testQuran.verse(const VerseRef(112, 2));
    expect(_paragraph(first), findsOneWidget);
    expect(_paragraph(second), findsNothing);
    expect(find.byType(RecallRating), findsNothing);

    await _tap(tester, find.text('الآية اللي بعدها'));
    expect(_paragraph(second), findsOneWidget);
    await _tap(tester, find.text('اربطهم ببعض'));
    expect(find.text('الآيات مع بعض'), findsOneWidget);
    final whole = tester
        .widget<RichText>(
          find.byWidgetPredicate(
            (w) =>
                w is RichText &&
                w.text
                    .toPlainText(includeSemanticsLabels: false)
                    .contains(first),
          ),
        )
        .text
        .toPlainText(includeSemanticsLabels: false);
    // Each verse as the source has it, followed by the sign of its end.
    expect(whole, '$first\u00A0\u06DD١ $second\u00A0\u06DD٢');

    await _tap(tester, find.widgetWithText(ChoiceChip, 'أول كلمة'));
    final hidden = find.bySemanticsLabel('كلمة مخفية، اضغط لكشفها');
    final words = first.split(' ').length + second.split(' ').length;
    expect(
      tester.widgetList<MemorizeWord>(find.byType(MemorizeWord)).length,
      words,
    );
    expect(hidden, findsNWidgets(words - 2));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await _tap(tester, hidden.first);
    expect(hidden, findsNWidgets(words - 3));
    semantics.dispose();

    await _tap(tester, find.widgetWithText(FilledButton, 'سهل'));
    final card = await _card(app);
    expect((card.step, card.dueDay), (1, '2026-03-11'));
    expect(find.byType(MemorizeVersesScreen), findsNothing);
  });

  testWidgets('a review starts joined, and can be given up', (tester) async {
    final app = TestApp();
    await app.db.saveQuranMemoCard(112, 1, 4, step: 2, dueDay: _today);
    await _open(tester, app, AppRoutes.memorizeVerses(112, 1, 4));
    expect(find.text('الآيات مع بعض'), findsOneWidget);
    await _tap(tester, find.byTooltip('شيله من الحفظ'));
    expect(await _cards(app), isEmpty);
  });

  testWidgets('a test asks, helps, and brings back what was missed', (
    tester,
  ) async {
    final app = TestApp();
    await app.db.saveQuranMemoCard(112, 1, 4, step: 2, dueDay: _today);
    await _open(tester, app, AppRoutes.memorizeVerses(112, 1, 4));
    await _tap(tester, find.text('اختبرني'));
    expect(find.byType(MemorizeTestScreen), findsOneWidget);
    await _tap(tester, find.text('أول كلمة'));

    // The first answer is asked for with help, the rest are known.
    var helped = false;
    for (var i = 0; i < 20; i++) {
      if (find.text('ساعدني').evaluate().isNotEmpty) {
        if (!helped) {
          helped = true;
          await _tap(tester, find.text('ساعدني'));
          await _tap(tester, find.byType(AppCard).first);
          await _tap(tester, find.text('اللي بعده'));
        } else {
          await _tap(tester, find.text('عرفتها'));
          await _tap(tester, find.text('أيوه، قلتها صح'));
        }
      } else if (find.byType(AppCard).evaluate().isNotEmpty) {
        await _tap(tester, find.byType(AppCard).first);
        await _tap(tester, find.text('اللي بعده'));
      } else {
        break;
      }
    }
    expect(find.textContaining('عرفت'), findsOneWidget);
    final cards = await _cards(app);
    // The passage starts over, and each missed verse comes back tomorrow.
    final passage = cards.firstWhere((c) => c.fromAyah == 1 && c.toAyah == 4);
    expect((passage.step, passage.dueDay), (0, '2026-03-11'));
    expect(
      cards.where((c) => c.fromAyah == c.toAyah && c.dueDay == '2026-03-11'),
      isNotEmpty,
    );
    await _tap(tester, find.text('خلاص'));
    expect(find.byType(MemorizeVersesScreen), findsOneWidget);
  });

  testWidgets('listening repeats what is shown', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('adhkari/audio'),
      (call) async {
        calls.add(call.method);
        return switch (call.method) {
          'play' => true,
          'position' => 0,
          'duration' => 11000,
          _ => null,
        };
      },
    );
    final app = TestApp();
    app.recitations.timings = sampleTimings;
    await _open(tester, app, AppRoutes.memorizeVerses(112, 1, 4));
    await _tap(tester, find.text('اسمع وردّد'));
    final now = _container(tester).read(recitationProvider)!;
    // The first verse is the one shown.
    expect((now.plan!.from, now.plan!.to), (1, 1));
    expect(calls, contains('play'));
    _container(tester).read(recitationProvider.notifier).stop();
    await tester.pumpAndSettle();
  });

  testWidgets('no button when listening is switched off', (tester) async {
    final app = TestApp(
      extra: [recitationsEnabledProvider.overrideWithValue(false)],
    );
    await _open(tester, app, AppRoutes.memorizeVerses(112, 1, 4));
    expect(find.byType(MemorizeVersesScreen), findsOneWidget);
    expect(find.text('اسمع وردّد'), findsNothing);
  });

  testWidgets('verses and adhkar are reviewed in one place', (tester) async {
    final app = TestApp();
    await app.db.saveMemoCard(devContent.adhkar.first.id, 0, _today);
    await app.db.saveQuranMemoCard(112, 1, 4, step: 0, dueDay: _today);
    await app.db.saveQuranMemoCard(113, 1, 5, step: 1, dueDay: '2026-03-20');
    await _open(tester, app, AppRoutes.memorize);
    expect(find.text('الحفظ (٢)'), findsOneWidget);
    expect(find.text('الآيات من ١ لـ ٤'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('الآيات من ١ لـ ٥'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await _tap(tester, find.text('الآيات من ١ لـ ٥'));
    expect(find.byType(MemorizeVersesScreen), findsOneWidget);
  });

  testWidgets('the home notice leads to the verses', (tester) async {
    final app = TestApp();
    await app.db.saveQuranMemoCard(112, 1, 4, step: 0, dueDay: _today);
    await app.pump(tester);
    await tester.scrollUntilVisible(
      find.text('راجعه دلوقتي'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _tap(tester, find.text('راجعه دلوقتي'));
    expect(find.byType(MemorizeVersesScreen), findsOneWidget);
  });

  testWidgets('a few minutes of reading, with their end', (tester) async {
    final app = TestApp();
    await _open(tester, app, AppRoutes.quran);
    await _tap(tester, find.widgetWithText(OutlinedButton, '٥'));
    expect(find.byType(QuranReaderScreen), findsOneWidget);
    final end = _container(tester).read(readingEndProvider)!;
    expect(testQuran.meta!.pageOf(end), greaterThan(1));
    expect(find.textContaining('اقرا لحد'), findsOneWidget);
    // The line stands under the page of the last verse, and nowhere before.
    final done = find.textContaining('لحد هنا النهارده');
    expect(done, findsNothing);
    tester.state<QuranPagesState>(find.byType(QuranPages)).show(end);
    await tester.pumpAndSettle();
    expect(done, findsWidgets);
    await _tap(tester, find.byType(BackButton));
    expect(_container(tester).read(readingEndProvider), isNull);
  });

  testWidgets('the scroll says where the reading ends', (tester) async {
    final app = TestApp(
      settings: const AppSettings(
        onboarded: true,
        quranLayout: QuranLayout.verses,
      ),
    );
    await _open(tester, app, AppRoutes.quran);
    await _tap(tester, find.widgetWithText(OutlinedButton, '٣'));
    final done = find.text('لحد هنا النهارده');
    expect(done, findsNothing);
    await tester.scrollUntilVisible(
      done,
      300,
      scrollable: find.byType(Scrollable).last,
      maxScrolls: 200,
    );
    expect(done, findsOneWidget);
  });

  for (final language in AppLanguage.values) {
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('${language.name}, ${theme.name}: fits a small phone', (
        tester,
      ) async {
        useSmallScreen(tester, textScale: 2);
        final app = TestApp(
          settings: AppSettings(
            onboarded: true,
            language: language,
            themeMode: theme,
            seniorMode: theme == ThemeMode.dark,
          ),
        );
        await app.db.saveQuranMemoCard(2, 281, 282, step: 0, dueDay: _today);
        // The longest verse there is, word by word.
        await _open(tester, app, AppRoutes.memorizeVerses(2, 282, 282));
        expect(tester.takeException(), isNull);
        _container(tester).read(routerProvider).go(AppRoutes.memorize);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        _container(tester).read(routerProvider).go(AppRoutes.quran);
        await tester.pumpAndSettle();
        await _tap(
          tester,
          find
              .descendant(
                of: find.byType(QuranTimeChoices),
                matching: find.byType(OutlinedButton),
              )
              .last,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
