import 'package:adhkari/app/icons.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/documentation_sheet.dart';
import 'package:adhkari/features/home/home_screen.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/onboarding/onboarding_screen.dart';
import 'package:adhkari/features/prayer/prayer_times_screen.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/features/session/session_screen.dart';
import 'package:adhkari/features/session/session_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

final _counter = find.byKey(const ValueKey('counter'));

SessionState _session(
  WidgetTester tester, [
  WirdKind kind = WirdKind.morning,
]) =>
    ProviderScope.containerOf(tester.element(find.byType(SessionScreen)))
        .read(sessionProvider(kind))
        .requireValue;

Future<void> _count(WidgetTester tester) async {
  await tester.tap(_counter);
  await tester.pumpAndSettle();
  // Outlasts the short pause after a completed dhikr.
  await tester.pump(const Duration(milliseconds: 450));
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
          ..physicalSize = const Size(412, 892)
          ..devicePixelRatio = 1;
    addTearDown(view.reset);
  });

  group('session', () {
    testWidgets('two taps from opening the app to the first count', (
      tester,
    ) async {
      final app = TestApp();
      await app.pump(tester);
      await tester.tap(find.text('ابدأ'));
      await tester.pumpAndSettle();
      await tester.tap(_counter);
      await tester.pumpAndSettle();
      final counts = await app.db.countsOf('2026-03-10', WirdKind.morning);
      expect(counts.single.count, 1);
      expect(app.platform.screenOn, isTrue);
    });

    testWidgets('the whole wird can be read to the end', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await tester.tap(find.text('ابدأ'));
      await tester.pumpAndSettle();
      var taps = 0;
      while (!_session(tester).finished) {
        await _count(tester);
        expect(++taps, lessThan(2000));
      }
      final wird = devContent.of(WirdKind.morning);
      expect(taps, wird.fold(0, (sum, d) => sum + d.repeat));
      expect(find.text('خلصت أذكار الصباح'), findsOneWidget);
      expect(await app.db.completedOn('2026-03-10'), {WirdKind.morning});

      await tester.tap(find.text('رجوع للرئيسية'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('خلصت أذكار الصباح'), findsOneWidget);
      expect(app.platform.screenOn, isFalse);
    });

    testWidgets('killing the app in the middle loses nothing', (tester) async {
      final app = TestApp();
      await app.pump(tester);
      await tester.tap(find.text('ابدأ'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 7; i++) {
        await _count(tester);
      }
      final before = _session(tester);
      await app.kill(tester);

      await app.pump(tester);
      await tester.tap(find.text('كمّل'));
      await tester.pumpAndSettle();
      final after = _session(tester);
      expect(after.current.dhikr.id, before.current.dhikr.id);
      expect(after.items.map((i) => i.count), before.items.map((i) => i.count));
    });

    testWidgets('a double tap does not spill into the next dhikr', (
      tester,
    ) async {
      await TestApp().pump(tester);
      await tester.tap(find.text('ابدأ'));
      await tester.pumpAndSettle();
      while (_session(tester).current.count + 1 <
          _session(tester).current.dhikr.repeat) {
        await _count(tester);
      }
      final index = _session(tester).index;
      await tester.tap(_counter);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(_counter);
      await tester.pumpAndSettle();
      expect(_session(tester).index, index + 1);
      expect(_session(tester).current.count, 0);
      await tester.pump(const Duration(milliseconds: 450));
    });

    testWidgets('undo, skip and return to the skipped ones', (tester) async {
      await TestApp().pump(tester);
      await tester.tap(find.text('ابدأ'));
      await tester.pumpAndSettle();
      await _count(tester);
      await tester.tap(find.text('تراجع'));
      await tester.pumpAndSettle();
      expect(_session(tester).items.every((i) => i.count == 0), isTrue);

      while (!_session(tester).finished) {
        await tester.tap(find.text('تخطٍّ'));
        await tester.pumpAndSettle();
      }
      expect(find.text('اتخطّيت كل الأذكار.'), findsOneWidget);
      await tester.tap(find.textContaining('ارجع للي اتخطّيته'));
      await tester.pumpAndSettle();
      expect(_session(tester).index, 0);
      expect(_session(tester).skippedCount, 0);
    });

    testWidgets('volume keys count only when chosen, and not behind a sheet', (
      tester,
    ) async {
      final app = TestApp(
        settings: const AppSettings(onboarded: true, volumeCount: true),
      );
      await app.pump(tester);
      expect(app.platform.capturing, isFalse);
      await tester.tap(find.text('ابدأ'));
      await tester.pumpAndSettle();
      expect(app.platform.capturing, isTrue);
      app.platform.onVolumeKey!();
      await tester.pumpAndSettle();
      int counts() => _session(tester).items.fold(0, (sum, i) => sum + i.count);
      expect(counts(), 1);
      await tester.pump(const Duration(milliseconds: 450));
      await tester.tap(find.byTooltip('التوثيق'));
      await tester.pumpAndSettle();
      app.platform.onVolumeKey!();
      await tester.pumpAndSettle();
      expect(counts(), 1);
    });

    testWidgets('manual advance waits for "next"', (tester) async {
      await TestApp(
        settings: const AppSettings(onboarded: true, autoAdvance: false),
      ).pump(tester);
      await tester.tap(find.text('ابدأ'));
      await tester.pumpAndSettle();
      final repeat = _session(tester).current.dhikr.repeat;
      for (var i = 0; i < repeat; i++) {
        await _count(tester);
      }
      expect(_session(tester).index, 0);
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      expect(_session(tester).index, 1);
    });

    testWidgets('no text is cut off at the largest size on a small phone', (
      tester,
    ) async {
      useSmallScreen(tester, textScale: 2);
      await TestApp(
        settings: const AppSettings(
          onboarded: true,
          fontSize: AppSettings.maxFontSize,
        ),
      ).pump(tester);
      await tester.scrollUntilVisible(find.text('ابدأ'), 100);
      // Clear of the bottom dock.
      await tester.ensureVisible(find.text('ابدأ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ابدأ'));
      await tester.pumpAndSettle();
      while (!_session(tester).finished) {
        final dhikr = _session(tester).current.dhikr;
        expect(tester.takeException(), isNull, reason: dhikr.id);
        final text = find.byWidgetPredicate(
          (w) => w is Text && w.data == null
              ? w.textSpan!.toPlainText().contains(dhikr.words.last)
              : w is Text && w.data!.contains(dhikr.words.last),
        );
        expect(text, findsWidgets, reason: dhikr.id);
        final width = tester.getSize(text.first).width;
        expect(width, lessThanOrEqualTo(320 - 40), reason: dhikr.id);
        await tester.tap(find.text('تخطٍّ'));
        await tester.pumpAndSettle();
      }
    });
  });

  testWidgets('the documentation card shows empty fields as missing', (
    tester,
  ) async {
    await TestApp().pump(tester);
    await tester.tap(find.text('ابدأ'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('التوثيق'));
    await tester.pumpAndSettle();
    expect(find.byType(DocumentationSheet), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(DocumentationSheet),
        matching: find.textContaining('لم يُراجع'),
      ),
      findsNothing,
    );
  });

  testWidgets('onboarding is shown once and asks for the permission up front', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = TestApp(settings: const AppSettings());
    await app.pump(tester);
    expect(find.byType(OnboardingScreen), findsOneWidget);
    // The look is changed on the spot; light is the start.
    expect(
      Theme.of(tester.element(find.byType(OnboardingScreen))).brightness,
      Brightness.light,
    );
    await tester.tap(find.text('داكن'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(OnboardingScreen))).brightness,
      Brightness.dark,
    );
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    // The picture of the day can be sent at once.
    await tester.tap(find.text('جرّب تبعت دي دلوقتي'));
    await tester.pumpAndSettle();
    expect(find.byType(ShareSheet), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ShareSheet), findsNothing);
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(app.reminders.requests, 0);
    // Everything is preselected.
    await tester.tap(find.text('مواقيت الصلاة'));
    await tester.pumpAndSettle();
    // No dialog of the app comes before the one of Android.
    await tester.tap(find.widgetWithText(FilledButton, 'شغّل التذكيرات'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(app.reminders.requests, 1);
    // The after-prayer adhkar ask for a city, and leaving is fine.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    final stored = await AppSettings.load(app.db);
    expect(stored.onboarded, isTrue);
    expect(stored.themeMode, ThemeMode.dark);
    expect(stored.pictures.daily, isTrue);
    expect(stored.offerSeen, AppSettings.offerVersion);
    expect(stored.reminders[WirdKind.morning]!.enabled, isTrue);
    expect(stored.reminders[WirdKind.evening]!.enabled, isTrue);
    expect(stored.reminders[WirdKind.sleep]!.enabled, isTrue);
    expect(stored.nudges.enabled, isTrue);
    expect(stored.nudges.perDay, 3);
    expect(stored.message.enabled, isTrue);
    expect(stored.prayerAlerts.enabled, isFalse);
  });

  testWidgets('choosing a city shows its times and links a reminder', (
    tester,
  ) async {
    final app = TestApp();
    app.reminders.allowed = true;
    await app.pump(tester);
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    // Without a city, the card on the home screen opens the list at once.
    await tester.scrollUntilVisible(find.text('اختار المدينة'), 100);
    await tap(find.text('اختار المدينة'));
    await tester.enterText(find.byType(TextField), 'المنصوره');
    await tester.pumpAndSettle();
    await tap(find.text('المنصورة'));
    var stored = await AppSettings.load(app.db);
    expect(stored.prayer!.city.name, 'El Mansura');
    expect(stored.prayer!.method, PrayerMethod.egyptian);
    // The card now names the next prayer and opens its times.
    await tap(find.text('الصلاة الجاية'));
    expect(find.byType(PrayerTimesScreen), findsOneWidget);
    // Over the hero, and on the row of that prayer.
    expect(find.text('الصلاة الجاية'), findsNWidgets(2));

    await tester.scrollUntilVisible(find.text('ضبط الدقايق'), 100);
    await tap(find.text('ضبط الدقايق'));
    await tap(find.byTooltip('الفجر: زوّد دقيقة'));
    stored = await AppSettings.load(app.db);
    expect(stored.prayer!.adjustments, {PrayerTime.fajr: 1});

    // The row of the alerts stands above the calculation settings.
    await tester.scrollUntilVisible(find.text('تنبيهات الصلاة'), -100);
    await tap(find.text('تنبيهات الصلاة'));
    await tap(find.text('أذكار المساء'));
    await tap(find.byTooltip('غيّر الوقت: أذكار المساء'));
    await tap(find.text('بعد العصر'));
    await tap(find.text('بعدها بكام دقيقة'));
    await tap(find.text('٣٠ دقيقة'));
    stored = await AppSettings.load(app.db);
    final evening = stored.reminders[WirdKind.evening]!;
    expect(evening.enabled, isTrue);
    expect(evening.prayer, PrayerTime.asr);
    expect(evening.offset, 30);
  });

  testWidgets('English turns the layout around and shows the translation', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    await tester.tap(find.byTooltip('الإعدادات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('المظهر واللغة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance and language'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(SessionScreen));
    expect(Directionality.of(context), TextDirection.ltr);
    final dhikr = _session(tester).current.dhikr;
    final arabic = tester.element(find.text(dhikr.text));
    expect(Directionality.of(arabic), TextDirection.rtl);
    expect(find.text(dhikr.english!.text!), findsOneWidget);
    await tester.tap(find.byTooltip('Source and details'));
    await tester.pumpAndSettle();
    expect(find.text(dhikr.english!.source!), findsOneWidget);
    expect((await AppSettings.load(app.db)).showTranslation, isTrue);
  });

  testWidgets('search, open, save as favorite and memorize', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await tester.tap(find.text('الأذكار'));
    await tester.pumpAndSettle();
    final dhikr = devContent.adhkar.last;
    await tester.enterText(
      find.byType(TextField),
      dhikr.words.take(4).join(' '),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DhikrTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('ضيف للمفضلة'));
    await tester.scrollUntilVisible(find.text('احفظه'), 200);
    await tester.tap(find.text('احفظه'));
    await tester.pumpAndSettle();
    expect(await app.db.select(app.db.favorites).get(), hasLength(1));

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('امسح البحث'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('المحفوظة'));
    await tester.pumpAndSettle();
    expect(find.byType(DhikrTile), findsOneWidget);

    await tester.tap(find.textContaining('الحفظ'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DhikrTile).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('أول كلمة'));
    await tester.pumpAndSettle();
    final hidden = find.bySemanticsLabel('كلمة مخفية، اضغط لكشفها');
    final before = hidden.evaluate().length;
    expect(before, greaterThan(0));
    await tester.tap(hidden.first);
    await tester.pumpAndSettle();
    expect(hidden.evaluate().length, before - 1);
    await tester.scrollUntilVisible(find.text('سهل'), 200);
    await tester.tap(find.text('سهل'));
    await tester.pumpAndSettle();
    final card = await app.db.select(app.db.memoCards).getSingle();
    expect((card.step, card.dueDay), (1, '2026-03-11'));
    expect(find.text('مفيش مراجعة النهارده.'), findsOneWidget);
  });

  testWidgets('tasbih counts, keeps its number and saves to the log', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    Future<void> openTasbih() async {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('السبحة'),
        ),
      );
      await tester.pumpAndSettle();
    }

    await openTasbih();
    await tester.tap(find.text('حدّد الهدف'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '0');
    await tester.tap(find.text('احفظ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('اكتب رقم من'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '٣');
    await tester.tap(find.text('احفظ'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const ValueKey('tasbih-counter')));
      await tester.pumpAndSettle();
    }
    expect(find.text('وصلت للهدف'), findsOneWidget);

    await app.kill(tester);
    await app.pump(tester);
    await openTasbih();
    expect(find.text('٣'), findsOneWidget);
    await tester.tap(find.text('احفظ وابدأ من جديد'));
    await tester.pumpAndSettle();
    expect(find.text('٠'), findsOneWidget);
    expect((await app.db.select(app.db.tasbihEntries).getSingle()).count, 3);
  });

  testWidgets('calendar marks reading days and welcomes back after a break', (
    tester,
  ) async {
    final app = TestApp();
    await app.db.saveStep(
      day: '2026-03-05',
      kind: WirdKind.morning,
      dhikrId: 'x',
      count: 1,
      skipped: false,
      currentId: 'x',
    );
    await app.pump(tester);
    expect(find.text('أهلًا برجوعك. نبدأ من هنا.'), findsOneWidget);
    // The last thing on the home screen.
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أيامك'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('٥ مارس، قريت فيه')), findsWidgets);
  });

  testWidgets('backup from the settings, there and back', (tester) async {
    final app = TestApp();
    await app.db.setFavorite('b', app.now, on: true);
    await app.pump(tester);
    await tester.tap(find.byTooltip('الإعدادات'));
    await tester.pumpAndSettle();
    // Under the card of the other program.
    final backup = find.text('النسخة الاحتياطية');
    await tester.scrollUntilVisible(
      backup,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(backup);
    await tester.pumpAndSettle();
    await tester.tap(backup);
    await tester.pumpAndSettle();
    await tester.tap(find.text('احفظ نسخة'));
    await tester.pumpAndSettle();
    expect(app.platform.savedFile, isNotNull);

    await app.db.setFavorite('b', app.now, on: false);
    app.platform.fileToOpen = app.platform.savedFile;
    await tester.tap(find.text('رجّع نسخة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بدّل'));
    await tester.pumpAndSettle();
    expect((await app.db.select(app.db.favorites).getSingle()).dhikrId, 'b');
  });

  testWidgets('the time-limited wird appears once priorities exist', (
    tester,
  ) async {
    await TestApp().pump(tester);
    expect(find.text('معاك وقت قد إيه؟'), findsNothing);

    final ranked = ContentLibrary(
      version: 't',
      adhkar: [
        for (final (i, d) in devContent.of(WirdKind.morning).indexed)
          Dhikr(
            id: d.id,
            kinds: d.kinds,
            order: d.order,
            text: d.text,
            quranRefs: d.quranRefs,
            repeat: d.repeat,
            reviewed: false,
            priority: i + 1,
          ),
      ],
    );
    final app = TestApp(content: ranked);
    await app.pump(tester);
    await tester.tap(find.text('معاك وقت قد إيه؟'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('٣ دقايق'));
    await tester.pumpAndSettle();
    final session = _session(tester);
    expect(session.minutes, 3);
    expect(
      session.items.length,
      inExclusiveRange(0, ranked.of(WirdKind.morning).length),
    );
  });

  testWidgets('a chapter leads to a dhikr that can be counted', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await tester.tap(find.text('الأذكار'));
    await tester.pumpAndSettle();
    final chapter = find.text('المرض والألم');
    await tester.scrollUntilVisible(
      chapter,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(chapter);
    await tester.pumpAndSettle();
    await tester.tap(chapter);
    await tester.pumpAndSettle();

    final dhikr = devContent
        .inChapter(Chapter.illness)
        .firstWhere((d) => d.repeat > 1);
    expect(find.text(dhikr.occasion!), findsWidgets);
    await tester.tap(find.text(dhikr.text));
    await tester.pumpAndSettle();
    for (var i = 0; i < dhikr.repeat; i++) {
      await tester.tap(find.byKey(const ValueKey('counter')));
      await tester.pump();
    }
    expect(find.text('التالي'), findsOneWidget);

    // It moves on by itself, and the count is there on the way back.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text(dhikr.text), findsNothing);
    await tester.tap(find.text('الذكر اللي قبله'));
    await tester.pumpAndSettle();
    expect(find.text('التالي'), findsOneWidget);

    await tester.tap(find.byIcon(AppIcons.info));
    await tester.pumpAndSettle();
    expect(find.text('الحديث كامل'), findsOneWidget);
    expect(find.text(dhikr.hadith!), findsOneWidget);
  });

  test('the adhkar after prayer start over once they were finished', () async {
    Future<void> finish(WirdKind kind, bool startsOver) async {
      final app = TestApp();
      final wird = devContent.of(kind);
      for (final d in wird) {
        await app.db.saveStep(
          day: '2026-03-10',
          kind: kind,
          dhikrId: d.id,
          count: d.repeat,
          skipped: false,
          currentId: d.id,
        );
      }
      await app.db.markCompleted('2026-03-10', kind, app.now);
      final container = ProviderContainer(overrides: app.overrides);
      final sub = container.listen(sessionProvider(kind), (_, _) {});
      final state = await container.read(sessionProvider(kind).future);
      expect(state.finished, !startsOver);
      expect(state.completeCount, startsOver ? 0 : wird.length);
      expect(await app.db.completedOn('2026-03-10'), {kind});
      sub.close();
      container.dispose();
      await app.db.close();
    }

    await finish(WirdKind.afterPrayer, true);
    await finish(WirdKind.sleep, false);
  });

  testWidgets('without content the app still opens', (tester) async {
    await TestApp(
      content: ContentLibrary(version: 't', adhkar: const []),
      showsUnreviewed: false,
    ).pump(tester);
    expect(find.text('مفيش أذكار متاحة في النسخة دي.'), findsOneWidget);
    expect(find.text('قريبًا'), findsNothing);
  });
}
