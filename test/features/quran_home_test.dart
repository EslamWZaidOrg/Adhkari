import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/khatma/khatma_screen.dart';
import 'package:adhkari/features/quran/quran_home_screen.dart';
import 'package:adhkari/features/quran/quran_marks_screen.dart';
import 'package:adhkari/features/quran/quran_reminders_screen.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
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

/// A 360 dp phone at normal text size.
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('continue, four doors in one row, then the index', (
    tester,
  ) async {
    _phone(tester);
    final app = TestApp();
    await _open(tester, app, AppRoutes.quran);
    final doors = ['استماع', 'الختمة', 'الحفظ', 'العلامات'];
    // The button at the top says "listen" too.
    Finder inPage(String text) => find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.text(text),
    );
    final tops = {for (final door in doors) tester.getTopLeft(inPage(door)).dy};
    expect(tops, hasLength(1));
    // No name and no choice of minutes takes a second line.
    for (final door in doors) {
      expect(tester.getSize(inPage(door)).height, lessThan(30));
    }
    expect(
      tester.getTopLeft(find.text('ابدأ القراءة')).dy,
      lessThan(tops.single),
    );
    expect(tester.getTopLeft(find.text('السور')).dy, greaterThan(tops.single));

    await tester.tap(find.text('العلامات'));
    await tester.pumpAndSettle();
    expect(find.byType(QuranMarksScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الختمة'));
    await tester.pumpAndSettle();
    expect(find.byType(KhatmaScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(QuranHomeScreen), findsOneWidget);
  });

  testWidgets('the bell opens every reminder of the Quran', (tester) async {
    final app = TestApp();
    await _open(tester, app, AppRoutes.quran);
    await tester.tap(find.byTooltip('تنبيهات القرآن'));
    await tester.pumpAndSettle();
    expect(find.byType(QuranRemindersScreen), findsOneWidget);
    expect(find.text('ورد القراءة اليومي'), findsOneWidget);
    expect(find.text('تذكير بالختمة'), findsOneWidget);
    expect(find.text('مراجعة الحفظ'), findsOneWidget);
    expect(find.byType(Switch), findsNWidgets(3));

    app.reminders.allowed = true;
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(
      _container(tester).read(settingsProvider).quranReminder.enabled,
      isTrue,
    );
  });

  test('a reading reminder every day, not on a day that was read', () {
    const settings = AppSettings(
      quranReminder: ExtraReminder(20 * 60, enabled: true),
    );
    List<DateTime> at(ReminderFacts facts, [AppSettings s = settings]) => [
      for (final p in planAll(
        now: DateTime(2026, 3, 10, 8),
        settings: s,
        content: devContent,
        facts: facts,
      ))
        if (p.source is QuranDue && p.at.isAfter(DateTime(2026, 3, 10))) p.at,
    ];
    expect(at(const ReminderFacts()).first, DateTime(2026, 3, 10, 20));
    expect(at(const ReminderFacts()), hasLength(extraDays));
    expect(
      at(const ReminderFacts(quranReadToday: true)).first,
      DateTime(2026, 3, 11, 20),
    );
    expect(at(const ReminderFacts(), const AppSettings()), isEmpty);
    expect({
      for (final p in planAll(
        now: DateTime(2026, 3, 10, 8),
        settings: settings,
        content: devContent,
        facts: const ReminderFacts(),
      ))
        if (p.source is QuranDue) p.id,
    }, everyElement(inInclusiveRange(1880, 1899)));
  });

  test('the day that was read is known to the plan', () async {
    final db = memoryDatabase();
    addTearDown(db.close);
    const settings = AppSettings(
      quranReminder: ExtraReminder(20 * 60, enabled: true),
    );
    Future<bool> read() async => (await loadReminderFacts(
      db: db,
      settings: settings,
      content: devContent,
      now: DateTime(2026, 3, 10, 8),
    )).quranReadToday;
    expect(await read(), isFalse);
    await db.addQuranReading(_today, 0, 5);
    expect(await read(), isTrue);
  });

  test('the setting is kept', () {
    const settings = AppSettings(
      quranReminder: ExtraReminder(7 * 60, enabled: true),
    );
    final read = AppSettings.fromJson(settings.toJson()).quranReminder;
    expect((read.enabled, read.value), (true, 7 * 60));
    expect(const AppSettings().quranReminder.enabled, isFalse);
  });
}
