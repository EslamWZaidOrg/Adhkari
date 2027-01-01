import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/family_khatma.dart';
import 'package:adhkari/core/khatma.dart';
import 'package:adhkari/core/khatma_code.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/sync.dart';
import 'package:adhkari/features/khatma/khatma_card.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/widget/home_widget_sync.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

const _today = '2026-03-10';

Future<void> _go(WidgetTester tester, String route) async {
  ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
      .read(routerProvider)
      .go(AppRoutes.home);
  await tester.pumpAndSettle();
  ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
      .read(routerProvider)
      .push(route)
      .ignore();
  await tester.pumpAndSettle();
}

/// Brings [finder] into view in the front list, and taps it.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
  }
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<int> _add(
  AppDatabase db, {
  String? end = '2026-04-08',
  int? minutes,
  int from = 0,
  int to = 6235,
  int? reached,
  String? shareId,
  int? part,
}) => db.addKhatma(
  KhatmasCompanion.insert(
    name: '',
    startDay: _today,
    endDay: Value(end),
    minutesPerDay: Value(minutes),
    fromIndex: from,
    toIndex: to,
    reachedIndex: Value(reached),
    shared: Value(shareId != null),
    shareId: Value(shareId),
    part: Value(part),
    parts: Value(part == null ? null : 3),
  ),
);

Future<Khatma> _only(AppDatabase db) async => (await db.allKhatmas()).single;

final _family = FamilyKhatma(
  id: 'AAAAAAAA',
  title: 'البيت',
  endDay: '2026-04-08',
  members: divideJuz(['سارة', '', 'عمر']),
);

Future<void> _keep(AppDatabase db) => changeFamilyKhatmas(db, (_) => [_family]);

String _link(KhatmaPartCode code) =>
    'adhkari://khatma/${encodeKhatmaCode(code)}';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('starts from the khatma door of the Quran tab', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('القرآن'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('الختمة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ختمة جديدة'));
    await tester.pumpAndSettle();
    // The date is in Ramadan, so it is offered too.
    expect(find.text('في رمضان'), findsOneWidget);
    await tester.tap(find.text('في ٣٠ يوم'));
    await tester.pumpAndSettle();
    // The reminder is offered there and then.
    await tester.tap(find.text('مش دلوقتي'));
    await tester.pumpAndSettle();

    final khatma = await _only(app.db);
    expect((khatma.fromIndex, khatma.toIndex), (0, 6235));
    expect(khatma.endDay, '2026-04-08');
    expect(find.byType(KhatmaCard), findsOneWidget);
    expect(find.text('جزء النهارده'), findsOneWidget);
  });

  testWidgets('minutes a day start a plan with no end', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await _go(tester, AppRoutes.khatmaNew);
    await _tap(tester, find.text('١٠ دقيقة'));
    await _tap(tester, find.text('مش دلوقتي'));
    final khatma = await _only(app.db);
    expect((khatma.endDay, khatma.minutesPerDay), (null, 10));
  });

  testWidgets('the offered reminder is switched on with what it needs', (
    tester,
  ) async {
    final app = TestApp()..reminders.exact = false;
    await app.pump(tester);
    await _go(tester, AppRoutes.khatmaNew);
    await _tap(tester, find.text('في ٣٠ يوم'));
    await tester.tap(find.text('فكّرني الساعة ٨:٠٠ م'));
    await tester.pumpAndSettle();
    // The permission to notify, then the one for the exact minute.
    await tester.tap(find.text('اسمح'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('افتح الصفحة'));
    await tester.pumpAndSettle();
    expect(app.reminders.requests, 1);
    expect(app.reminders.exactRequests, 1);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    expect(container.read(settingsProvider).khatmaReminder.enabled, isTrue);
    expect(find.text('هيفكرك النهاردة ٨:٠٠ م'), findsWidgets);

    await _go(tester, AppRoutes.khatma);
    await tester.scrollUntilVisible(
      find.text('تذكير بالختمة'),
      200,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    expect(find.text('هيفكرك النهاردة ٨:٠٠ م'), findsWidgets);
  });

  testWidgets('the home screen has one row for the khatma of today', (
    tester,
  ) async {
    final app = TestApp();
    await _add(app.db);
    await app.pump(tester);
    final row = find.byKey(const ValueKey('summary-quran'));
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: row, matching: find.text('جزء النهارده')),
      findsOneWidget,
    );
    expect(find.byType(KhatmaCard), findsNothing);
  });

  testWidgets('marks by hand, undoes, and reads up to a page', (tester) async {
    final app = TestApp();
    await _add(app.db);
    await app.pump(tester);
    await _go(tester, AppRoutes.khatma);

    await _tap(tester, find.text('جزء النهارده خلص'));
    expect(find.text('خلصت جزء النهارده'), findsOneWidget);
    expect((await _only(app.db)).reachedIndex, isNotNull);
    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();
    expect((await _only(app.db)).reachedIndex, isNull);

    await _tap(tester, find.text('قريت لحد صفحة…'));
    await tester.enterText(find.byType(TextField), '٢');
    await tester.pumpAndSettle();
    await tester.tap(find.text('احفظ'));
    await tester.pumpAndSettle();
    final khatma = await _only(app.db);
    expect(KhatmaText.of(testQuran)!.pageOf(khatma.reachedIndex!), 2);
  });

  testWidgets('the reminders and the widget follow a change', (tester) async {
    var syncs = 0;
    final app = TestApp(
      extra: [
        libraryUrlProvider.overrideWithValue(null),
        syncProvider.overrideWithValue(() async => syncs++),
      ],
    );
    await _add(app.db);
    await app.pump(tester);
    final before = syncs;
    await app.db.addQuranReading(_today, 0, 20);
    await tester.pumpAndSettle();
    expect(syncs, greaterThan(before));
  });

  testWidgets('pauses, resumes and deletes', (tester) async {
    final app = TestApp();
    await _add(app.db);
    await app.pump(tester);
    await _go(tester, AppRoutes.khatma);

    await _tap(tester, find.text('وقّف مؤقتًا'));
    expect((await _only(app.db)).pausedDay, _today);
    expect(find.text('الختمة متوقفة، ومكانك محفوظ.'), findsOneWidget);
    await _tap(tester, find.text('كمّل الختمة'));
    expect((await _only(app.db)).pausedDay, isNull);

    await _tap(tester, find.text('امسح'));
    await tester.tap(find.widgetWithText(TextButton, 'امسح').last);
    await tester.pumpAndSettle();
    expect(await app.db.allKhatmas(), isEmpty);
  });

  testWidgets('the end leads to a calm screen', (tester) async {
    final app = TestApp();
    await _add(app.db, end: _today);
    await app.pump(tester);
    await _go(tester, AppRoutes.khatma);
    await _tap(tester, find.text('جزء النهارده خلص'));
    expect(find.text('خلصت الختمة'), findsOneWidget);
    expect(find.text('ابدأ ختمة جديدة'), findsOneWidget);
    await _tap(tester, find.text('احكي لحد'));
    expect(app.platform.links.single, startsWith('whatsapp://send?text='));
  });

  testWidgets('an invitation is added with one tap, once', (tester) async {
    final app = TestApp();
    app.platform.incoming = _link(_family.invite(1, from: 'أحمد'));
    await app.pump(tester);
    expect(find.textContaining('أحمد بعتلك جزء'), findsOneWidget);
    expect(find.text('من الجزء ١١ للجزء ٢٠'), findsOneWidget);
    await _tap(tester, find.text('هقرا الجزء ده'));
    final khatma = await _only(app.db);
    expect(
      (khatma.shareId, khatma.part, khatma.parts, khatma.shared),
      ('AAAAAAAA', 2, 3, true),
    );
    expect((khatma.fromIndex, khatma.toIndex), juzVerses(testQuran, 11, 20));

    app.platform.incoming = _link(_family.invite(1));
    app.platform.onIncoming!();
    await tester.pumpAndSettle();
    expect(find.text('الجزء ده عندك'), findsOneWidget);
    expect(find.text('هقرا الجزء ده'), findsNothing);
  });

  testWidgets('a broken link says so', (tester) async {
    final app = TestApp();
    app.platform.incoming = 'adhkari://khatma/nothing';
    await app.pump(tester);
    expect(find.text('مقدرناش نفتح اللينك'), findsOneWidget);
    expect(await app.db.allKhatmas(), isEmpty);
  });

  testWidgets('the word that a part was read marks it, with a way back', (
    tester,
  ) async {
    final app = TestApp();
    await _keep(app.db);
    final done = KhatmaPartCode(
      kind: KhatmaCodeKind.done,
      id: _family.id,
      part: 3,
      parts: 3,
      fromJuz: 21,
      toJuz: 30,
      name: 'عمر',
    );
    app.platform.incoming = _link(done);
    await app.pump(tester);
    expect(find.text('اتعلّم إن الجزء ده خلص'), findsOneWidget);
    expect((await readFamilyKhatmas(app.db)).single.doneCount, 1);
    await _tap(tester, find.text('تراجع'));
    expect((await readFamilyKhatmas(app.db)).single.doneCount, 0);
  });

  testWidgets('the organizer divides, sends and takes a part', (tester) async {
    final app = TestApp(link: 'https://example.com/');
    await app.pump(tester);
    await _go(tester, AppRoutes.khatmaFamily);
    // One name is not a family.
    await tester.enterText(find.byType(TextField).first, 'سارة');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(find.text('اكتب اسمين على الأقل.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'عمر');
    await tester.pumpAndSettle();
    // The division is shown before anything is sent, the typed name too.
    expect(find.text('من الجزء ١ للجزء ١٥'), findsOneWidget);
    expect(find.text('من الجزء ١٦ للجزء ٣٠'), findsOneWidget);
    await _tap(tester, find.text('ابدأ وابعت للعيلة'));
    final family = (await readFamilyKhatmas(app.db)).single;
    expect([for (final m in family.members) m.name], ['سارة', 'عمر']);

    await _tap(tester, find.text('ابعت الجزء'));
    final sent = Uri.parse(app.platform.links.single).queryParameters['text']!;
    expect(sent, contains('https://example.com/#k='));
    final code = findKhatmaCode(sent) as KhatmaPartCode;
    expect((code.id, code.part, code.fromJuz), (family.id, 1, 1));

    await _tap(tester, find.text('ده جزئي'));
    final khatma = await _only(app.db);
    expect((khatma.shareId, khatma.part), (family.id, 1));
  });

  testWidgets('a finished part is sent back to its organizer', (tester) async {
    final app = TestApp();
    final id = await _add(
      app.db,
      to: 100,
      reached: 100,
      shareId: 'AAAAAAAA',
      part: 1,
    );
    await app.pump(tester);
    await _go(tester, AppRoutes.khatmaDone(id));
    await _tap(tester, find.text('ابعت: خلصت جزئي'));
    final sent = Uri.parse(app.platform.links.single).queryParameters['text']!;
    final code = findKhatmaCode(sent) as KhatmaPartCode;
    expect((code.kind, code.part), (KhatmaCodeKind.done, 1));
  });

  test('one reminder a day, not on a day that was read', () {
    final settings = AppSettings(
      khatmaReminder: const ReminderSetting(minute: 20 * 60, enabled: true),
    );
    List<DateTime> at(ReminderFacts facts) => [
      for (final p in planAll(
        now: DateTime(2026, 3, 10, 8),
        settings: settings,
        content: devContent,
        facts: facts,
      ))
        if (p.source is KhatmaDue && p.at.isAfter(DateTime(2026, 3, 10))) p.at,
    ];
    expect(at(const ReminderFacts()), isEmpty);
    expect(
      at(const ReminderFacts(khatmaFrom: _today)).first,
      DateTime(2026, 3, 10, 20),
    );
    expect(
      at(const ReminderFacts(khatmaFrom: _today, khatmaDone: true)).first,
      DateTime(2026, 3, 11, 20),
    );
    expect(
      at(const ReminderFacts(khatmaFrom: '2026-03-15')).first,
      DateTime(2026, 3, 15, 20),
    );
  });

  test('the reminder may follow a prayer', () {
    final settings = AppSettings(
      prayer: cairo,
      khatmaReminder: const ReminderSetting(
        minute: 0,
        enabled: true,
      ).after(PrayerAlerts.allPrayers.last),
    );
    final first = planAll(
      now: DateTime(2026, 3, 10, 8),
      settings: settings,
      content: devContent,
      facts: const ReminderFacts(khatmaFrom: _today),
    ).firstWhere((p) => p.source is KhatmaDue && p.at.day == 10);
    final isha = cairo
        .timesOn(DateTime(2026, 3, 10))
        .values
        .reduce((a, b) => a.isAfter(b) ? a : b);
    expect(first.at.difference(isha).inMinutes, inInclusiveRange(15, 40));
  });

  test('the facts and the widget follow the part of today', () async {
    final db = memoryDatabase();
    addTearDown(db.close);
    const settings = AppSettings(
      khatmaReminder: ReminderSetting(minute: 60, enabled: true),
    );
    final now = DateTime(2026, 3, 10, 8);
    Future<ReminderFacts> facts() => loadReminderFacts(
      db: db,
      settings: settings,
      content: devContent,
      now: now,
      quran: () async => testQuran,
    );
    Future<Object?> line() async => (await widgetData(
      db: db,
      settings: settings,
      content: devContent,
      now: now,
      quran: () async => testQuran,
    ))['khatma'];

    expect((await facts()).khatmaFrom, isNull);
    expect(await line(), isNull);

    await _add(db);
    expect((await facts()).khatmaDone, isFalse);
    expect((await line() as Map)['text'], contains('صفحة ١'));

    await db.addQuranReading(_today, 0, 400);
    expect((await facts()).khatmaDone, isTrue);
    expect((await line() as Map)['text'], contains('خلص'));
  });

  for (final language in AppLanguage.values) {
    for (final (name, settings) in [
      ('light', const AppSettings(onboarded: true)),
      ('dark', const AppSettings(onboarded: true, themeMode: ThemeMode.dark)),
      ('senior', const AppSettings(onboarded: true, seniorMode: true)),
    ]) {
      testWidgets('fits and reads well: ${language.code}, $name', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final app = TestApp(settings: settings.copyWith(language: language));
        await _keep(app.db);
        final own = await _add(app.db);
        await _add(app.db, end: null, minutes: 10, reached: 6235);
        final routes = [
          AppRoutes.home,
          AppRoutes.quran,
          AppRoutes.quranMarks,
          AppRoutes.quranReminders,
          AppRoutes.memorizeTest(112, 1, 4),
          AppRoutes.khatma,
          AppRoutes.khatmaNew,
          AppRoutes.khatmaEdit(own),
          AppRoutes.khatmaDone(own),
          AppRoutes.khatmaFamily,
          AppRoutes.khatmaFamilyOf(_family.id),
        ];
        Future<void> walk(Future<void> Function() check) async {
          await check();
          final list = find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axis == Axis.vertical,
              )
              .hitTestable();
          if (list.evaluate().isEmpty) return;
          for (var i = 0; i < 20; i++) {
            final position = tester.state<ScrollableState>(list.first).position;
            if (position.pixels >= position.maxScrollExtent) return;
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

        useSmallScreen(tester, textScale: 2);
        await app.pump(tester);
        for (final route in [...routes, AppRoutes.khatmaReceived]) {
          if (route == AppRoutes.khatmaReceived) {
            app.platform.incoming = _link(_family.invite(0, from: 'أحمد'));
            app.platform.onIncoming!();
            await tester.pumpAndSettle();
          } else {
            await _go(tester, route);
          }
          await walk(() async => expect(tester.takeException(), isNull));
        }

        tester.view.physicalSize = const Size(600, 6000);
        tester.platformDispatcher.textScaleFactorTestValue = 1;
        await tester.pumpAndSettle();
        for (final route in routes) {
          await _go(tester, route);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          // Contrast is in khatma_contrast_test: with real fonts the soft
          // edges of the letters are measured.
        }
        semantics.dispose();
      });
    }
  }
}
