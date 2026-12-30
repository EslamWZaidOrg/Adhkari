import 'dart:async';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/location.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/prayer/city_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

const _find = 'حدّد مكاني تلقائي';

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(600, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

ProviderContainer _container(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(NavigationBar, skipOffstage: false)),
);

Future<void> _go(WidgetTester tester, String route) async {
  _container(tester).read(routerProvider).push(route).ignore();
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Cairo read from the phone at [at].
PrayerSettings _located(DateTime at) => PrayerSettings.forCity(
  placeFor(const LocationFix(30.05, 31.25), testCities, at),
);

void main() {
  testWidgets('the city screen finds the phone and goes back', (tester) async {
    _tall(tester);
    final app = TestApp();
    await app.pump(tester);
    await _go(tester, AppRoutes.cities);
    // The first thing on the screen, before every city.
    expect(
      tester.getTopLeft(find.text(_find)).dy,
      lessThan(tester.getTopLeft(find.text('محافظات مصر')).dy),
    );
    expect(app.location.finds, isEmpty);
    await _tap(tester, find.text(_find));
    expect(app.location.finds, [true]);
    expect(find.byType(CityScreen), findsNothing);
    final stored = (await AppSettings.load(app.db)).prayer!;
    expect(stored.city.name, 'Tanta');
    expect(stored.city.located, isTrue);
    expect(stored.city.latitude, 30.79);
    expect(stored.method, PrayerMethod.egyptian);
  });

  testWidgets('governorates lead the list, with their capitals', (
    tester,
  ) async {
    _tall(tester);
    final app = TestApp();
    await app.pump(tester);
    await _go(tester, AppRoutes.cities);
    expect(find.text('محافظات مصر'), findsOneWidget);
    expect(find.text('القليوبية'), findsOneWidget);
    expect(find.text('بنها'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'الدقهلية');
    await tester.pumpAndSettle();
    expect(find.text(_find), findsNothing);
    await _tap(tester, find.text('المنصورة'));
    final stored = (await AppSettings.load(app.db)).prayer!;
    expect(stored.city.name, 'El Mansura');
    expect(stored.city.located, isFalse);
  });

  testWidgets('every failure says what to do', (tester) async {
    _tall(tester);
    final app = TestApp();
    await app.pump(tester);
    await _go(tester, AppRoutes.prayerTab);
    app.location.fix = null;

    Future<void> fails(LocationFailure failure, String words) async {
      app.location.failure = failure;
      await _tap(tester, find.text(_find));
      expect(find.textContaining(words), findsOneWidget);
    }

    await fails(LocationFailure.denied, 'من غير الإذن');
    expect(find.text('افتح إعدادات التطبيق'), findsNothing);
    await fails(LocationFailure.deniedForever, 'مقفول للتطبيق');
    await _tap(tester, find.text('افتح إعدادات التطبيق'));
    expect(app.location.appSettings, 1);
    await fails(LocationFailure.off, 'خدمة المكان مقفولة');
    await _tap(tester, find.text('افتح إعدادات المكان'));
    expect(app.location.locationSettings, 1);
    await fails(LocationFailure.notFound, 'معرفناش نحدد');
    expect((await AppSettings.load(app.db)).prayer, isNull);

    app.location.fix = const LocationFix(30.79, 31);
    await _tap(tester, find.text(_find));
    expect(find.textContaining('قريب من طنطا'), findsOneWidget);
  });

  testWidgets('closing the screen stops the search', (tester) async {
    _tall(tester);
    final app = TestApp();
    app.location.hold = Completer<void>();
    await app.pump(tester);
    await _go(tester, AppRoutes.cities);
    await tester.tap(find.text(_find));
    await tester.pump();
    expect(find.text('بندور على مكانك...'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(app.location.cancels, 1);
    app.location.hold!.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrolling the list while it searches keeps the answer', (
    tester,
  ) async {
    final app = TestApp();
    await app.pump(tester);
    app.location.hold = Completer<void>();
    await _go(tester, AppRoutes.cities);
    await tester.tap(find.text(_find));
    await tester.pump();
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -3000));
    await tester.pump(const Duration(seconds: 1));
    expect(app.location.cancels, 0);
    app.location.hold!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CityScreen), findsNothing);
  });

  testWidgets('a city chosen by hand still offers the location', (
    tester,
  ) async {
    _tall(tester);
    final app = TestApp(settings: AppSettings(onboarded: true, prayer: cairo));
    await app.pump(tester);
    await _go(tester, AppRoutes.qibla);
    await tester.tap(find.text(_find));
    await tester.pumpAndSettle();
    expect(app.location.finds, [true]);
    expect(find.text(_find), findsNothing);
    expect(find.byTooltip('حدّث مكاني'), findsOneWidget);
  });

  testWidgets('a far place is said to be far', (tester) async {
    _tall(tester);
    final app = TestApp();
    app.location.fix = const LocationFix(23, 27);
    await app.pump(tester);
    await _go(tester, AppRoutes.prayerTab);
    await _tap(tester, find.text(_find));
    expect(
      find.textContaining('أقرب مدينة في القائمة على بعد'),
      findsOneWidget,
    );
  });

  testWidgets('a located place fits large text with every warning', (
    tester,
  ) async {
    useSmallScreen(tester, textScale: 2);
    final app = TestApp(
      settings: AppSettings(
        onboarded: true,
        prayer: _located(DateTime(2026, 3, 10, 7)),
      ),
    );
    await app.pump(tester);
    // The home screen, with the longer name of the place.
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await _go(tester, AppRoutes.prayerTab);
    expect(tester.takeException(), isNull);
    await _go(tester, AppRoutes.qibla);
    app.compass.add(136, low: true, disturbed: true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (var i = 0; i < 10; i++) {
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('the refresh button reads the place again', (tester) async {
    _tall(tester);
    final app = TestApp(
      settings: AppSettings(
        onboarded: true,
        prayer: _located(DateTime(2026, 3, 10, 7)),
      ),
    );
    await app.pump(tester);
    await _go(tester, AppRoutes.qibla);
    await _tap(tester, find.byTooltip('حدّث مكاني'));
    expect(app.location.finds, [true]);
    expect(find.textContaining('قريب من طنطا'), findsOneWidget);
    expect(find.text('مكانك اتحدّث'), findsOneWidget);
  });

  group('when the app opens', () {
    Future<TestApp> open(
      WidgetTester tester, {
      required PrayerSettings prayer,
      bool allowed = true,
      LocationFix fix = const LocationFix(30.79, 31),
    }) async {
      final app = TestApp(
        settings: AppSettings(onboarded: true, prayer: prayer),
      );
      app.location
        ..allowed = allowed
        ..fix = fix;
      await app.pump(tester);
      return app;
    }

    final old = DateTime(2026, 3, 9, 8);

    testWidgets('an old location is read again, without asking', (
      tester,
    ) async {
      final app = await open(tester, prayer: _located(old));
      expect(app.location.finds, [false]);
      final stored = (await AppSettings.load(app.db)).prayer!;
      expect(stored.city.name, 'Tanta');
      expect(stored.city.locatedAt, app.now);
    });

    testWidgets('a small move only marks it fresh', (tester) async {
      final app = await open(
        tester,
        prayer: _located(old),
        fix: const LocationFix(30.06, 31.25),
      );
      final stored = (await AppSettings.load(app.db)).prayer!;
      expect(stored.city.latitude, 30.05);
      expect(stored.city.locatedAt, app.now);
    });

    testWidgets('a fresh one, a chosen city and no permission are left', (
      tester,
    ) async {
      var app = await open(tester, prayer: _located(DateTime(2026, 3, 10, 7)));
      expect(app.location.finds, isEmpty);
      await app.kill(tester);
      app = await open(tester, prayer: cairo);
      expect(app.location.finds, isEmpty);
      await app.kill(tester);
      app = await open(tester, prayer: _located(old), allowed: false);
      expect(app.location.finds, isEmpty);
    });
  });

  testWidgets('the new screens fit large text on a small phone', (
    tester,
  ) async {
    useSmallScreen(tester, textScale: 2);
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      for (final language in AppLanguage.values) {
        final app = TestApp(
          settings: AppSettings(
            onboarded: true,
            themeMode: mode,
            language: language,
          ),
        );
        app.location
          ..fix = null
          ..failure = LocationFailure.deniedForever;
        await app.pump(tester);
        await _go(tester, AppRoutes.cities);
        final label = language == AppLanguage.arabic
            ? _find
            : 'Find my location automatically';
        await _tap(tester, find.text(label));
        expect(tester.takeException(), isNull);
        await app.kill(tester);
      }
    }
  });
}
