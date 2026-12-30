import 'dart:convert';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/online_library/library_share.dart';
import 'package:adhkari/features/online_library/library_state.dart';
import 'package:adhkari/features/online_library/library_widgets.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';
import '../support/library.dart';

void main() {
  setUpAll(loadAppFonts);

  final ar = lookupAppLocalizations(const Locale('ar'));
  const link = 'https://app.example.org/';

  TestLibrary filled() {
    final library = TestLibrary();
    final article = itemJson(
      'b',
      type: 'article',
      category: 'k',
      body: [
        {'t': 'h', 'text': 'a heading'},
        {'t': 'p', 'text': 'a paragraph'},
        {'t': 'quote', 'text': 'a quote', 'source': 'of the quote'},
        {'t': 'li', 'text': 'a line'},
      ],
    );
    final categories = [
      {'id': 'k', 'nameAr': 'قسم', 'nameEn': 'Part'},
    ];
    library.transport.pages.addAll({
      '/v1/library': pageJson([itemJson('a'), article]),
      '/v1/library?type=image': pageJson([
        itemJson('a'),
      ], categories: categories),
      '/v1/library?type=article': pageJson([article], categories: categories),
      '/v1/library?type=article&category=k': pageJson([]),
      '/v1/items/b': jsonEncode({'schema': 1, 'item': article}),
    });
    return library;
  }

  Future<TestApp> open(
    WidgetTester tester,
    TestLibrary library, {
    String? route,
    DateTime? now,
    AppSettings settings = const AppSettings(onboarded: true),
  }) async {
    final app = TestApp(
      extra: library.overrides,
      link: link,
      now: now,
      settings: settings,
    );
    await app.pump(tester);
    if (route != null) {
      ProviderScope.containerOf(tester.element(find.byType(Scaffold).first))
          .read(routerProvider)
          .push(route)
          .ignore();
      await tester.pumpAndSettle();
    }
    return app;
  }

  /// Scrolls down until [finder] can be touched. The cards of the home screen
  /// stay alive out of sight, where they are not laid out.
  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    final list = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last;
    bool reached() {
      final laidOut = finder.evaluate().any(
        (e) => (e.renderObject! as RenderBox).hasSize,
      );
      return laidOut && finder.hitTestable().evaluate().isNotEmpty;
    }

    await tester.pumpAndSettle();
    for (var i = 0; i < 40 && !reached(); i++) {
      await tester.drag(list, const Offset(0, -120));
      await tester.pumpAndSettle();
    }
    expect(finder.hitTestable(), findsWidgets);
  }

  testWidgets('with no server there is nothing of it', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text(ar.olibTitle), findsNothing);
    final router = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    ).read(routerProvider);
    router.go(AppRoutes.onlineLibrary);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.home);
    router.go(AppRoutes.settings);
    await tester.pumpAndSettle();
    expect(find.text(ar.olibClear), findsNothing);
  });

  testWidgets('the home shows the newest after the shares', (tester) async {
    final library = filled();
    await open(tester, library);
    await scrollTo(tester, find.text(ar.olibSeeAll));
    expect(find.text('title a'), findsOneWidget);
    expect(find.text('title b'), findsOneWidget);
    await tester.tap(find.text(ar.olibSeeAll));
    await tester.pumpAndSettle();
    expect(find.text(ar.olibImages), findsOneWidget);
  });

  testWidgets('an empty library, or no network at first, shows nothing', (
    tester,
  ) async {
    for (final offline in [true, false]) {
      final library = TestLibrary();
      library.transport.offline = offline;
      library.transport.pages['/v1/library'] = pageJson([]);
      final app = await open(tester, library);
      await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(library.transport.asked, isNotEmpty);
      expect(find.text(ar.olibTitle), findsNothing);
      await app.kill(tester);
    }
  });

  testWidgets('the home asks at most every half hour', (tester) async {
    final library = filled();
    var app = await open(tester, library, now: DateTime(2026, 3, 10, 8));
    await scrollTo(tester, find.text(ar.olibSeeAll));
    int lists() =>
        library.transport.asked.where((u) => u.path == '/v1/library').length;
    expect(lists(), 1);
    await app.kill(tester);

    app = await open(tester, library, now: DateTime(2026, 3, 10, 8, 29));
    await scrollTo(tester, find.text(ar.olibSeeAll));
    expect(lists(), 1);
    expect(find.text('title a'), findsOneWidget);
    await app.kill(tester);

    library.transport.offline = true;
    await open(tester, library, now: DateTime(2026, 3, 10, 8, 31));
    await scrollTo(tester, find.text(ar.olibSeeAll));
    expect(lists(), 2);
    // Offline, what was seen stays and no error shows.
    expect(find.text('title a'), findsOneWidget);
    expect(find.text(ar.olibOffline), findsNothing);
  });

  testWidgets('pictures, articles, categories and their states', (
    tester,
  ) async {
    final library = filled();
    await open(tester, library, route: AppRoutes.onlineLibrary);
    expect(find.text('title a'), findsOneWidget);

    await tester.tap(find.text(ar.olibArticles));
    await tester.pumpAndSettle();
    expect(find.byType(ArticleRow), findsOneWidget);
    expect(find.text('summary b'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'قسم'));
    await tester.pumpAndSettle();
    expect(find.text(ar.olibEmptyHere), findsOneWidget);
  });

  testWidgets('offline shows what was kept and says so', (tester) async {
    final library = filled();
    var app = await open(tester, library, route: AppRoutes.onlineLibrary);
    await app.kill(tester);
    library.transport.offline = true;
    app = await open(tester, library, route: AppRoutes.onlineLibrary);
    expect(find.text('title a'), findsOneWidget);
    expect(find.text(ar.olibOfflineCached), findsOneWidget);

    await tester.tap(find.text(ar.olibArticles));
    await tester.pumpAndSettle();
    expect(find.text(ar.olibOffline), findsOneWidget);
    library.transport.offline = false;
    await tester.tap(find.text(ar.olibRetry));
    await tester.pumpAndSettle();
    expect(find.text('title b'), findsOneWidget);
  });

  testWidgets('a newer server asks for an update', (tester) async {
    final library = filled();
    library.transport.pages['/v1/library?type=image'] = pageJson([], schema: 9);
    final app = await open(tester, library, route: AppRoutes.onlineLibrary);
    expect(find.text(ar.olibTooOld), findsOneWidget);
    await tester.tap(find.text(ar.olibGetUpdate));
    expect(app.platform.links, [link]);
  });

  testWidgets('the next page comes by scrolling', (tester) async {
    final library = TestLibrary();
    library.transport.pages.addAll({
      '/v1/library': pageJson([]),
      '/v1/library?type=image': pageJson([
        for (var i = 0; i < 6; i++) itemJson('a$i'),
      ], next: 'two'),
      '/v1/library?type=image&cursor=two': pageJson([
        itemJson('a5'),
        itemJson('z'),
      ]),
    });
    await open(tester, library, route: AppRoutes.onlineLibrary);
    await scrollTo(tester, find.text('title z'));
    expect(find.text('title a5'), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.text('title z')),
    );
    expect(
      container
          .read(libraryFeedProvider((kind: LibraryKind.image, category: null)))
          .items,
      hasLength(7),
    );
  });

  testWidgets('a picture goes to WhatsApp with its source, and counts', (
    tester,
  ) async {
    final library = filled();
    final app = await open(tester, library, route: AppRoutes.onlineLibrary);
    await scrollTo(tester, find.text('title a'));
    await tester.tap(find.text('title a'));
    await tester.pumpAndSettle();
    expect(find.text(ar.olibSource('test source')), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(InteractiveViewer)),
    );

    await tester.tap(find.text(ar.shareWhatsApp));
    await tester.pumpAndSettle();
    final sent = app.platform.images.single;
    expect(sent.pngs.single, dot);
    expect(sent.package, 'com.whatsapp');
    expect(
      sent.text,
      [
        'title a',
        ar.olibSource('test source'),
        '',
        ar.shareAppName,
        link,
      ].join('\n'),
    );
    expect(container.read(settingsProvider).shareStats.total, 1);

    await tester.tap(find.text(ar.shareSave));
    await tester.pumpAndSettle();
    expect(app.platform.saved, hasLength(1));
  });

  testWidgets('an article reads and shares with every source', (tester) async {
    final library = filled();
    final app = await open(tester, library, route: AppRoutes.onlineItem('b'));
    for (final text in ['a heading', 'a paragraph', 'a quote', 'a line']) {
      await scrollTo(tester, find.text(text));
    }
    await scrollTo(tester, find.text(ar.olibShare));
    expect(find.text(ar.olibSource('test source')), findsOneWidget);
    await tester.tap(find.text(ar.olibShare));
    await tester.pumpAndSettle();
    expect(
      app.platform.shared,
      [
        'title b',
        '',
        'a heading',
        '',
        'a paragraph',
        '',
        'a quote',
        ar.olibSource('of the quote'),
        '',
        'a line',
        '',
        ar.olibSource('test source'),
        '',
        ar.shareAppName,
        link,
      ].join('\n'),
    );
  });

  testWidgets('an item that was taken back says so', (tester) async {
    await open(tester, filled(), route: AppRoutes.onlineItem('gone'));
    expect(find.text(ar.olibNotFound), findsOneWidget);
    expect(find.text(ar.olibRetry), findsNothing);
  });

  testWidgets('the settings clear what is kept', (tester) async {
    final library = filled();
    await open(tester, library);
    await scrollTo(tester, find.text(ar.olibSeeAll));
    expect(library.folder.listSync(), isNotEmpty);
    final router = ProviderScope.containerOf(
      tester.element(find.text(ar.olibSeeAll)),
    ).read(routerProvider);
    router.push(AppRoutes.settings).ignore();
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text(ar.olibClear));
    library.transport.offline = true;
    await tester.tap(find.text(ar.olibClear));
    await tester.pumpAndSettle();
    expect(find.text(ar.olibCleared), findsOneWidget);
    expect(library.folder.existsSync(), isFalse);
  });

  for (final language in AppLanguage.values) {
    testWidgets('large text on a small phone, ${language.code}', (
      tester,
    ) async {
      useSmallScreen(tester, textScale: 2);
      final library = filled();
      for (final (route, finder) in [
        (null, null),
        (AppRoutes.onlineLibrary, null),
        (AppRoutes.onlineItem('b'), null),
      ]) {
        final app = await open(
          tester,
          library,
          route: route,
          settings: AppSettings(
            onboarded: true,
            language: language,
            seniorMode: language == AppLanguage.arabic,
          ),
        );
        final list = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        );
        for (var i = 0; i < 8; i++) {
          await tester.drag(list.last, const Offset(0, -350));
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull, reason: '$route $finder');
        await app.kill(tester);
      }
      // The picture screen.
      final app = await open(
        tester,
        library,
        route: AppRoutes.onlineLibrary,
        settings: AppSettings(onboarded: true, language: language),
      );
      await scrollTo(tester, find.text('title a'));
      await tester.tap(find.text('title a'));
      await tester.pumpAndSettle();
      final l10n = lookupAppLocalizations(language.locale);
      await scrollTo(tester, find.text(l10n.shareSave));
      expect(tester.takeException(), isNull);
      await app.kill(tester);
    });
  }

  test('a PNG is sent as it is', () async {
    final image = parseLibraryPage(
      pageJson([itemJson('a')]),
      Uri.parse(testLibrary),
    ).items.single.image!;
    expect(await libraryPng(dot, image), dot);
  });

  testWidgets('a JPEG or WebP picture is sent as a PNG', (tester) async {
    final image = parseLibraryPage(
      pageJson([itemJson('a')]),
      Uri.parse(testLibrary),
    ).items.single.image!;
    // Four by two pixels of one color.
    const pictures = [
      '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDABALDA4MChAODQ4SERATGCgaGBYWGDEj'
          'JR0oOjM9PDkzODdASFxOQERXRTc4UG1RV19iZ2hnPk1xeXBkeFxlZ2P/wAALCAAC'
          'AAQBAREA/8QAFAABAAAAAAAAAAAAAAAAAAAABf/EABQQAQAAAAAAAAAAAAAAAAAA'
          'AAD/2gAIAQEAAD8Aaf/Z',
      'UklGRjQAAABXRUJQVlA4ICgAAACQAQCdASoEAAIAAUAmJaACdLoAA5gA/vEpL/xa'
          'HWh1oaOu7D5aiAAA',
    ];
    await tester.runAsync(() async {
      for (final picture in pictures) {
        final png = await libraryPng(base64Decode(picture), image);
        expect(png.sublist(1, 4), 'PNG'.codeUnits);
      }
    });
  });

  test('a text knows its direction', () {
    expect(libraryDirection('123 «نص'), TextDirection.rtl);
    expect(libraryDirection('1. A text'), TextDirection.ltr);
    expect(libraryDirection(''), TextDirection.rtl);
  });
}
