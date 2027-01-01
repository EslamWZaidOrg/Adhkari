import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/hijri.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/ramadan_countdown.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/home_summary.dart';
import 'package:adhkari/features/progress/progress_screen.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

Finder _row(String name) => find.byKey(ValueKey('summary-$name'));

void main() {
  test('Ramadan is counted down to from sixty days before', () {
    var first = DateTime(2026, 12, 1);
    while (hijriDateOf(first).month != 9) {
      first = DateTime(first.year, first.month, first.day + 1);
    }
    DateTime before(int days) =>
        DateTime(first.year, first.month, first.day - days, 12);
    expect(ramadanAt(before(1)), (day: null, left: 1));
    expect(ramadanAt(before(60)), (day: null, left: 60));
    expect(ramadanAt(before(61)), isNull);
    expect(ramadanAt(before(0)), (day: 1, left: null));
    expect(ramadanAt(before(-9)), (day: 10, left: null));
    // The correction of the Hijri date moves the count with it.
    expect(ramadanAt(before(3), shift: (_) => 1), (day: null, left: 2));
  });

  testWidgets('no card with nothing to say, and a row for each thing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = TestApp(now: DateTime(2027, 1, 5, 8));
    await app.pump(tester);
    expect(_row('quran'), findsNothing);
    expect(_row('wird'), findsNothing);
    expect(_row('ramadan'), findsOneWidget);
    expect(find.text('فاضل على رمضان'), findsOneWidget);

    await saveQuranPlace(
      app.db,
      QuranPlace(const VerseRef(18, 10), testQuran.surah(18).name),
    );
    final dhikr = devContent.adhkar.firstWhere((d) => d.isCounted);
    await app.db
        .into(app.db.myWirdItems)
        .insert(
          MyWirdItemsCompanion.insert(
            wird: AppDatabase.myWirdId,
            dhikrId: dhikr.id,
            position: 0,
            times: 3,
          ),
        );
    await tester.pumpAndSettle();
    expect(find.text('سورة الكهف · آية ١٠'), findsOneWidget);
    expect(
      find.descendant(of: _row('wird'), matching: find.text('٠ من ١')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.tap(_row('ramadan'));
    await tester.pumpAndSettle();
    expect(find.byType(ProgressScreen), findsOneWidget);
  });

  testWidgets('in Ramadan the card of the season says it, unless it is off', (
    tester,
  ) async {
    // The day of the other tests is in Ramadan.
    await TestApp().pump(tester);
    expect(find.byType(HomeSummary), findsOneWidget);
    expect(_row('ramadan'), findsNothing);

    const off = AppSettings(onboarded: true);
    await TestApp(
      settings: off.copyWith(seasons: off.seasons.copyWith(enabled: false)),
    ).pump(tester);
    expect(_row('ramadan'), findsOneWidget);
  });

  testWidgets('this week says what was read and opens your days', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    // A Tuesday, so the week began on Saturday the 7th.
    final app = TestApp(now: DateTime(2026, 3, 10, 8));
    await app.db
        .into(app.db.sessions)
        .insert(
          SessionsCompanion.insert(
            day: '2026-03-08',
            kind: WirdKind.morning.category,
            completedAt: Value(DateTime(2026, 3, 8, 7, 10)),
          ),
        );
    await app.pump(tester);
    expect(find.bySemanticsLabel('الأحد: الصبح خلص، المسا لأ'), findsOneWidget);
    expect(find.bySemanticsLabel('السبت: الصبح لأ، المسا لأ'), findsOneWidget);
    expect(find.bySemanticsLabel('الجمعة: لسه ما جاش'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('week-2026-03-07')));
    await tester.pumpAndSettle();
    expect(find.byType(ProgressScreen), findsOneWidget);
    semantics.dispose();
  });
}
