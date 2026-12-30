import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/prayer/city_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

/// Tall enough for the whole of a screen.
void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(600, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<ProviderContainer> _open(WidgetTester tester, TestApp app) async {
  await app.pump(tester);
  final container = ProviderScope.containerOf(
    tester.element(find.byType(NavigationBar)),
  );
  container.read(routerProvider).push(AppRoutes.qibla).ignore();
  await tester.pumpAndSettle();
  return container;
}

TestApp _app({PrayerSettings? prayer, bool haptics = true}) => TestApp(
  settings: AppSettings(
    onboarded: true,
    haptics: haptics,
    prayer: prayer ?? cairo,
  ),
);

PrayerSettings _city(String name) =>
    PrayerSettings.forCity(testCities.cities.firstWhere((c) => c.name == name));

/// The vibrations asked of the phone from now on.
List<Object?> _haptics(WidgetTester tester) {
  final calls = <Object?>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return calls;
}

Future<void> _say(WidgetTester tester, TestApp app, double heading) async {
  // The first reading is taken as it is, the next ones are smoothed.
  for (var i = 0; i < 30; i++) {
    app.compass.add(heading);
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('without a city it asks to choose one', (tester) async {
    final app = TestApp();
    await _open(tester, app);
    expect(app.compass.started, 0);
    await tester.tap(find.text('اختار المدينة'));
    await tester.pumpAndSettle();
    expect(find.byType(CityScreen), findsOneWidget);
  });

  testWidgets('it says how to turn, then that the phone faces the qibla', (
    tester,
  ) async {
    _tall(tester);
    final app = _app();
    await _open(tester, app);
    expect(app.compass.city?.name, 'Cairo');
    expect(find.text('١٣٦°'), findsOneWidget);
    expect(find.textContaining('مستنيين قراءة البوصلة'), findsOneWidget);
    final buzzes = _haptics(tester);

    app.compass.add(96);
    await tester.pumpAndSettle();
    expect(find.text('لف على يمينك ٤٠°'), findsOneWidget);
    expect(find.text('إنت متجه للقبلة'), findsNothing);
    expect(buzzes, isEmpty);

    await _say(tester, app, 134);
    expect(find.text('إنت متجه للقبلة'), findsOneWidget);
    expect(buzzes, ['HapticFeedbackType.lightImpact']);
    // Trembling around the edge does not buzz again.
    await _say(tester, app, 130);
    expect(find.text('إنت متجه للقبلة'), findsOneWidget);
    await _say(tester, app, 136);
    expect(buzzes, hasLength(1));

    await _say(tester, app, 176);
    expect(find.text('لف على شمالك ٤٠°'), findsOneWidget);
    await _say(tester, app, 136);
    expect(buzzes, hasLength(2));
  });

  testWidgets('no vibration when it is turned off', (tester) async {
    final app = _app(haptics: false);
    await _open(tester, app);
    final buzzes = _haptics(tester);
    await _say(tester, app, 136);
    expect(find.text('إنت متجه للقبلة'), findsOneWidget);
    expect(buzzes, isEmpty);
  });

  testWidgets('a screen reader is not told of every movement', (tester) async {
    final semantics = tester.ensureSemantics();
    final app = _app();
    await _open(tester, app);
    app.compass.add(96);
    await tester.pumpAndSettle();
    final first = find.bySemanticsLabel('لف على يمينك ٤٠°');
    expect(first, findsOneWidget);
    expect(tester.getSemantics(first).flagsCollection.isLiveRegion, isTrue);

    // Soon after, the words on the screen change and the spoken ones do not.
    app.now = app.now.add(const Duration(seconds: 1));
    await _say(tester, app, 110);
    expect(find.text('لف على يمينك ٢٦°'), findsOneWidget);
    expect(find.bySemanticsLabel('لف على يمينك ٤٠°'), findsOneWidget);

    app.now = app.now.add(const Duration(seconds: 4));
    await _say(tester, app, 110);
    expect(find.bySemanticsLabel('لف على يمينك ٢٥°'), findsOneWidget);

    // Facing it is said at once.
    await _say(tester, app, 136);
    expect(find.bySemanticsLabel('إنت متجه للقبلة'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a weak compass asks for a figure eight', (tester) async {
    final app = _app();
    await _open(tester, app);
    app.compass.add(10, low: true);
    await tester.pumpAndSettle();
    expect(find.textContaining('على شكل رقم'), findsOneWidget);
    app.compass.add(10);
    await tester.pumpAndSettle();
    expect(find.textContaining('على شكل رقم'), findsNothing);
  });

  testWidgets('an unreliable compass never says that you face it', (
    tester,
  ) async {
    _tall(tester);
    final app = _app();
    await _open(tester, app);
    final buzzes = _haptics(tester);
    app.compass.add(136, disturbed: true);
    await tester.pumpAndSettle();
    expect(find.text('إنت متجه للقبلة'), findsNothing);
    expect(find.text('الاتجاه مش مضمون دلوقتي'), findsOneWidget);
    expect(find.textContaining('فيه معدن أو مغناطيس'), findsOneWidget);
    app.compass.add(136, low: true);
    await tester.pumpAndSettle();
    expect(find.text('إنت متجه للقبلة'), findsNothing);
    expect(find.textContaining('على شكل رقم'), findsOneWidget);
    expect(buzzes, isEmpty);
    app.compass.add(136);
    await tester.pumpAndSettle();
    expect(find.text('إنت متجه للقبلة'), findsOneWidget);
    expect(buzzes, hasLength(1));
  });

  testWidgets('by day the sun checks the compass, at night it says nothing', (
    tester,
  ) async {
    _tall(tester);
    final app = _app()..now = DateTime.utc(2026, 3, 10, 7);
    await _open(tester, app);
    app.compass.add(10);
    await tester.pumpAndSettle();
    expect(find.textContaining('وجّه علامة الشمس'), findsOneWidget);
    expect(find.textContaining('متبصش في الشمس'), findsOneWidget);
    // Without a compass, the qibla from the sun itself.
    app.compass.fail();
    await tester.pumpAndSettle();
    expect(find.textContaining('تقدر تعرفها من الشمس'), findsOneWidget);

    final night = _app()..now = DateTime.utc(2026, 3, 10, 21);
    await _open(tester, night);
    night.compass.add(10);
    await tester.pumpAndSettle();
    expect(find.textContaining('الشمس'), findsNothing);
  });

  testWidgets('a phone without a compass gets the angle from north', (
    tester,
  ) async {
    _tall(tester);
    final app = _app();
    await _open(tester, app);
    app.compass.fail();
    await tester.pumpAndSettle();
    expect(find.textContaining('مفيهوش بوصلة'), findsOneWidget);
    expect(find.textContaining('١٣٦°'), findsNWidgets(2));
    expect(app.compass.listening, isFalse);
    expect(app.compass.started, 1);
  });

  testWidgets('the sensor runs only while the screen is visible', (
    tester,
  ) async {
    final app = _app();
    final container = await _open(tester, app);
    expect(app.compass.listening, isTrue);

    void lifecycle(AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.hidden);
    await tester.pumpAndSettle();
    expect(app.compass.listening, isFalse);
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(app.compass.listening, isTrue);

    // Another screen on top of it.
    await tester.tap(find.byTooltip('غيّر المدينة'));
    await tester.pumpAndSettle();
    expect(app.compass.listening, isFalse);
    container.read(routerProvider).pop();
    await tester.pumpAndSettle();
    expect(app.compass.listening, isTrue);

    container.read(routerProvider).pop();
    await tester.pumpAndSettle();
    expect(app.compass.listening, isFalse);
  });

  testWidgets('the prayer tab listens only while it is the one shown', (
    tester,
  ) async {
    _tall(tester);
    final app = _app();
    await app.pump(tester);
    expect(app.compass.started, 0);
    Finder tab(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );
    Future<void> go(String label) async {
      await tester.tap(tab(label));
      await tester.pumpAndSettle();
    }

    await go('الصلاة');
    expect(app.compass.listening, isTrue);
    await go('الرئيسية');
    expect(app.compass.listening, isFalse);
    await go('السبحة');
    expect(app.compass.listening, isFalse);
    await go('الصلاة');
    expect(app.compass.listening, isTrue);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(NavigationBar)),
    );
    container.read(routerProvider).push(AppRoutes.cities).ignore();
    await tester.pumpAndSettle();
    expect(app.compass.listening, isFalse);
    container.read(routerProvider).pop();
    await tester.pumpAndSettle();
    expect(app.compass.listening, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pumpAndSettle();
    expect(app.compass.listening, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(app.compass.listening, isTrue);
  });

  testWidgets('the small compass opens the full one and both keep reading', (
    tester,
  ) async {
    _tall(tester);
    final app = _app();
    await app.pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('الصلاة'),
      ),
    );
    await tester.pumpAndSettle();
    app.compass.add(96);
    await tester.pumpAndSettle();
    expect(find.text('لف على يمينك ٤٠°'), findsOneWidget);

    await tester.tap(find.text('افتح البوصلة'));
    await tester.pumpAndSettle();
    expect(app.compass.listening, isTrue);
    expect(app.compass.started, 1);
    await _say(tester, app, 136);
    expect(find.text('إنت متجه للقبلة'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(app.compass.listening, isTrue);
  });

  testWidgets('the small compass says that there is none', (tester) async {
    _tall(tester);
    final app = _app();
    await app.pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('الصلاة'),
      ),
    );
    await tester.pumpAndSettle();
    app.compass.fail();
    await tester.pumpAndSettle();
    expect(find.text('موبايلك مفيهوش بوصلة'), findsOneWidget);
    expect(app.compass.listening, isFalse);
  });

  testWidgets('the prayer tab without a city invites to choose one', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('الصلاة'),
      ),
    );
    await tester.pumpAndSettle();
    expect(app.compass.started, 0);
    expect(find.byType(FilledButton), findsOneWidget);
    await tester.ensureVisible(find.text('اختار المدينة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اختار المدينة'));
    await tester.pumpAndSettle();
    expect(find.byType(CityScreen), findsOneWidget);
  });

  testWidgets('in Makkah it gives no direction', (tester) async {
    final app = _app(prayer: _city('Makkah'));
    await _open(tester, app);
    expect(find.textContaining('مش دقيق هنا'), findsOneWidget);
    expect(find.textContaining('°'), findsNothing);
    expect(app.compass.started, 0);
  });

  testWidgets('near Makkah it warns that the place matters', (tester) async {
    _tall(tester);
    final app = _app(prayer: _city('Jeddah'));
    await _open(tester, app);
    expect(find.textContaining('إنت قريب من مكة'), findsOneWidget);
    expect(app.compass.listening, isTrue);
  });

  testWidgets('every reading state is readable, in large text too', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      for (final (size, scale) in [
        (const Size(600, 2000), 1.0),
        (const Size(320, 568), 2.0),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final app = TestApp(
          settings: AppSettings(
            onboarded: true,
            themeMode: mode,
            prayer: cairo,
          ),
        );
        await _open(tester, app);
        for (final (heading, low) in [(10.0, true), (136.0, false)]) {
          app.compass.add(heading, low: low);
          await _say(tester, app, heading);
          expect(tester.takeException(), isNull);
          if (scale == 1) {
            await expectLater(tester, meetsGuideline(textContrastGuideline));
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
          }
        }
      }
    }
    semantics.dispose();
  });
}
