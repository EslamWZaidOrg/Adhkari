import 'dart:async';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/quran/quran_reader_screen.dart';
import 'package:adhkari/features/quran/tafsir_sheet.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

final _routes = {
  'home': AppRoutes.home,
  'library': AppRoutes.library,
  'memorize': AppRoutes.memorize,
  'saved': AppRoutes.saved,
  'prayer tab': AppRoutes.prayerTab,
  'tasbih': AppRoutes.tasbih,
  'settings': AppRoutes.settings,
  'settings, reading': AppRoutes.settingsReading,
  'settings, appearance': AppRoutes.settingsAppearance,
  'settings, counting': AppRoutes.settingsCounting,
  'settings, reminders': AppRoutes.settingsReminders,
  'settings, day': AppRoutes.settingsDay,
  'settings, about': AppRoutes.settingsAbout,
  'reminders': AppRoutes.reminders,
  'reminder help': AppRoutes.reminderHelp,
  'prayer times': AppRoutes.prayerTimes,
  'cities': AppRoutes.cities,
  'qibla': AppRoutes.qibla,
  'prayer month': AppRoutes.prayerMonth,
  'adhan': AppRoutes.adhan,
  'progress': AppRoutes.progress,
  'sources': AppRoutes.sources,
  'reciter pictures': AppRoutes.reciterPictures,
  'privacy': AppRoutes.privacy,
  'onboarding': AppRoutes.onboarding,
  'session': AppRoutes.session(WirdKind.morning),
  'wird list': AppRoutes.wird(WirdKind.evening),
  'dhikr': AppRoutes.dhikr(devContent.adhkar.first.id),
  'chapter': AppRoutes.chapter(Chapter.prayer),
  'dhikr of a chapter': AppRoutes.dhikr(
    devContent.inChapter(Chapter.illness).first.id,
  ),
  'after prayer': AppRoutes.session(WirdKind.afterPrayer),
  'memorize dhikr': AppRoutes.memorizeDhikr(devContent.adhkar.last.id),
  'memorize verses': AppRoutes.memorizeVerses(112, 1, 4),
  'memorize one verse': AppRoutes.memorizeVerses(2, 255, 255),
  'quran': AppRoutes.quran,
  'quran marks': AppRoutes.quranMarks,
  'quran reminders': AppRoutes.quranReminders,
  'memorizing test': AppRoutes.memorizeTest(112, 1, 4),
  'listening': AppRoutes.listen,
  'reciters': AppRoutes.listenReciters,
  'downloads': AppRoutes.listenDownloads,
  'khatma': AppRoutes.khatma,
  'new khatma': AppRoutes.khatmaNew,
  'family khatma': AppRoutes.khatmaFamily,
  'quran reader': AppRoutes.quranRead(const VerseRef(1, 1)),
  'quran reader, deep in a surah': AppRoutes.quranRead(const VerseRef(13, 15)),
};

/// English, with a city, reminders that follow it and both translations.
final _everythingOn = AppSettings(
  onboarded: true,
  themeMode: ThemeMode.light,
  language: AppLanguage.english,
  showTranslation: true,
  showTransliteration: true,
  prayer: cairo,
  reminders: {
    for (final kind in WirdKind.timed)
      kind: ReminderSetting(
        enabled: true,
        minute: 0,
        prayer: ReminderSetting.prayers[kind]!.first,
      ),
  },
);

Future<void> _open(WidgetTester tester, TestApp app, String route) async {
  await app.pump(tester);
  final container = ProviderScope.containerOf(
    tester.element(find.byType(NavigationBar)),
  );
  container.read(routerProvider).go(route);
  await tester.pumpAndSettle();
}

/// Visits everything in the first scrollable list.
Future<void> _scrollThrough(
  WidgetTester tester,
  Future<void> Function() check,
) async {
  await check();
  // The reading screens also turn pages sideways.
  final scrollable = find
      .byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical)
      .hitTestable();
  if (scrollable.evaluate().isEmpty) return;
  for (var i = 0; i < 12; i++) {
    final position = tester.state<ScrollableState>(scrollable.first).position;
    if (position.pixels >= position.maxScrollExtent) {
      return;
    }
    position.jumpTo(
      (position.pixels + position.viewportDimension * 0.8).clamp(
        0,
        position.maxScrollExtent,
      ),
    );
    await tester.pumpAndSettle();
    await check();
  }
}

/// Tall enough to show everything without scrolling. The test font draws solid
/// boxes, which makes the contrast measurement exact.
void _useTallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(600, 6000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  for (final MapEntry(key: name, value: route) in _routes.entries) {
    testWidgets('$name: labels, touch targets and contrast', (tester) async {
      _useTallScreen(tester);
      final semantics = tester.ensureSemantics();
      for (final settings in [
        const AppSettings(onboarded: true, themeMode: ThemeMode.light),
        const AppSettings(onboarded: true, themeMode: ThemeMode.dark),
        _everythingOn,
      ]) {
        await _open(tester, TestApp(settings: settings), route);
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
      for (final settings in [
        const AppSettings(onboarded: true),
        const AppSettings(onboarded: true, seniorMode: true),
        _everythingOn,
      ]) {
        await _open(tester, TestApp(settings: settings), route);
        await _scrollThrough(
          tester,
          () async => expect(tester.takeException(), isNull),
        );
      }
    });
  }

  testWidgets('minute adjustments fit on a small phone at 200% text', (
    tester,
  ) async {
    useSmallScreen(tester, textScale: 2);
    await _open(
      tester,
      TestApp(settings: _everythingOn),
      AppRoutes.prayerTimes,
    );
    final title = find.text('Adjust the minutes');
    await tester.scrollUntilVisible(
      title,
      200,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.ensureVisible(title);
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(find.text('Fajr'), findsWidgets);
    await _scrollThrough(
      tester,
      () async => expect(tester.takeException(), isNull),
    );
  });

  testWidgets('the opened notification sections stay usable', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final large in [false, true]) {
      large ? useSmallScreen(tester, textScale: 2) : _useTallScreen(tester);
      final settings = _everythingOn.copyWith(
        prayerAlerts: const PrayerAlerts(enabled: true),
        nudges: const NudgeSettings(enabled: true, friday: true),
      );
      final app = TestApp(settings: settings)..reminders.allowed = true;
      await app.kill(tester);
      await _open(tester, app, AppRoutes.reminders);
      for (var i = 0; i < 3; i++) {
        final closed = find.text('Details');
        final list = find.byType(Scrollable).hitTestable().first;
        final position = tester.state<ScrollableState>(list).position;
        // The list builds its rows as they come near.
        while (closed.evaluate().isEmpty &&
            position.pixels < position.maxScrollExtent) {
          position.jumpTo(position.pixels + 100);
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(closed.first);
        await tester.pumpAndSettle();
        await tester.tap(closed.first);
        await tester.pumpAndSettle();
      }
      if (large) {
        final list = find.byType(Scrollable).hitTestable().first;
        tester.state<ScrollableState>(list).position.jumpTo(0);
        await tester.pumpAndSettle();
        await _scrollThrough(
          tester,
          () async => expect(tester.takeException(), isNull),
        );
      } else {
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }
    }
    semantics.dispose();
  });

  testWidgets('the other layouts of the Quran and the tafsir sheet', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    for (final large in [false, true]) {
      large ? useSmallScreen(tester, textScale: 2) : _useTallScreen(tester);
      Future<void> check() async {
        expect(tester.takeException(), isNull);
        if (large) return;
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }

      for (final layout in [QuranLayout.flow, QuranLayout.verses]) {
        final app = TestApp(
          settings: AppSettings(
            onboarded: true,
            themeMode: ThemeMode.light,
            quranLayout: layout,
          ),
        );
        await app.kill(tester);
        await _open(tester, app, AppRoutes.quranRead(const VerseRef(13, 15)));
        await check();
      }

      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        final app = TestApp(
          settings: AppSettings(onboarded: true, themeMode: mode),
        );
        await app.kill(tester);
        await _open(tester, app, AppRoutes.quranRead(const VerseRef(112, 1)));
        unawaited(
          showTafsir(
            tester.element(find.byType(QuranReaderScreen)),
            surah: 112,
            ayah: 1,
            surahName: testQuran.surah(112).name,
            verseText: testQuran.verse(const VerseRef(112, 1)),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsOneWidget);
        await check();
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
      }
    }
    semantics.dispose();
  });

  testWidgets('contrast holds at all parts of the day', (tester) async {
    _useTallScreen(tester);
    final semantics = tester.ensureSemantics();
    for (final hour in [6, 12, 16, 20, 23]) {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        final app = TestApp(
          now: DateTime(2026, 3, 10, hour),
          settings: AppSettings(onboarded: true, themeMode: mode),
        );
        await _open(tester, app, AppRoutes.session(WirdKind.evening));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }
    }
    semantics.dispose();
  });

  testWidgets('senior mode hides the memorization tab', (tester) async {
    await TestApp(
      settings: const AppSettings(onboarded: true, seniorMode: true),
    ).pump(tester);
    expect(find.text('الحفظ'), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('السبحة'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tasbih-counter')), findsOneWidget);
    expect(find.byType(ReminderEditor), findsNothing);
  });
}
