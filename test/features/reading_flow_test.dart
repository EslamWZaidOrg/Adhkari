import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_screen.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/dhikr/documentation_sheet.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/features/session/session_screen.dart';
import 'package:adhkari/features/session/session_state.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

const _kind = WirdKind.morning;
const _day = '2026-03-10';
final _wird = devContent.of(_kind);
final _counter = find.byKey(const ValueKey('counter'));
const _moveOn = Duration(milliseconds: 400);

/// The first of the wird that is said more than once.
final _repeated = _wird.indexWhere((d) => d.repeat > 1);

Future<GoRouter> _open(WidgetTester tester, TestApp app, String route) async {
  await app.pump(tester);
  final router = ProviderScope.containerOf(
    tester.element(find.byType(NavigationBar)),
  ).read(routerProvider);
  router.push(route).ignore();
  await tester.pumpAndSettle();
  return router;
}

SessionState _session(WidgetTester tester, [WirdKind kind = _kind]) =>
    ProviderScope.containerOf(tester.element(find.byType(SessionScreen)))
        .read(sessionProvider(kind))
        .requireValue;

/// The adhkar whose text is in view.
List<String> _shown(WidgetTester tester) => [
  for (final text
      in find.byType(DhikrText).hitTestable().evaluate().map((e) => e.widget))
    (text as DhikrText).dhikr.id,
];

Future<void> _swipe(WidgetTester tester, {required bool forward}) async {
  // The next page lies to the left, so it is dragged in towards the right.
  await tester.drag(find.byType(PageView), Offset(forward ? 320 : -320, 0));
  await tester.pumpAndSettle();
}

Future<void> _complete(
  TestApp app,
  WirdKind kind,
  Iterable<Dhikr> adhkar,
) async {
  for (final d in adhkar) {
    await app.db.saveStep(
      day: _day,
      kind: kind,
      dhikrId: d.id,
      count: d.repeat,
      skipped: false,
      currentId: d.id,
    );
  }
}

Finder _tile(String id) =>
    find.byWidgetPredicate((w) => w is DhikrTile && w.dhikr.id == id);

/// Scrolls the list to the card and taps near its top.
Future<void> _tapTile(WidgetTester tester, String id) async {
  await tester.scrollUntilVisible(
    _tile(id),
    300,
    scrollable: find.byType(Scrollable).hitTestable().first,
  );
  await Scrollable.ensureVisible(tester.element(_tile(id)));
  await tester.pumpAndSettle();
  await tester.tapAt(tester.getTopLeft(_tile(id)) + const Offset(100, 30));
  await tester.pumpAndSettle();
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

  test('times are written as they are said', () {
    final ar = lookupAppLocalizations(const Locale('ar'));
    final en = lookupAppLocalizations(const Locale('en'));
    expect(
      [
        for (final n in [1, 2, 3, 11, 100]) ar.times(n, '$n'),
      ],
      ['مرة واحدة', 'مرتين', '3 مرات', '11 مرة', '100 مرة'],
    );
    expect(
      [
        for (final n in [1, 2, 3, 11, 100]) en.times(n, '$n'),
      ],
      ['once', '2 times', '3 times', '11 times', '100 times'],
    );
  });

  group('from the wird list', () {
    testWidgets('a card opens the reading there, which goes on by itself', (
      tester,
    ) async {
      final app = TestApp();
      await _open(tester, app, AppRoutes.wird(_kind));
      final at = _repeated;
      await _tapTile(tester, _wird[at].id);
      expect(_session(tester).index, at);
      expect(_shown(tester), [_wird[at].id]);
      expect((await app.db.session(_day, _kind))!.currentId, _wird[at].id);

      for (var i = 0; i < _wird[at].repeat; i++) {
        await tester.tap(_counter);
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(_session(tester).index, at + 1);
      expect(_shown(tester), [_wird[at + 1].id]);
      await tester.pump(_moveOn);
    });

    testWidgets('the cards show the whole text, the times and the progress', (
      tester,
    ) async {
      final app = TestApp();
      final counted = _wird[_repeated];
      await app.db.saveStep(
        day: _day,
        kind: _kind,
        dhikrId: counted.id,
        count: 1,
        skipped: false,
        currentId: counted.id,
      );
      await _complete(app, _kind, [_wird.first]);
      await _open(tester, app, AppRoutes.wird(_kind));
      final l10n = lookupAppLocalizations(const Locale('ar'));
      const number = AppSettings(onboarded: true);
      Finder inTile(Dhikr d, String text) =>
          find.descendant(of: _tile(d.id), matching: find.text(text));

      expect(find.text('كمّل'), findsOneWidget);
      expect(inTile(_wird.first, 'تم'), findsOneWidget);
      expect(
        inTile(
          _wird.first,
          '${number.number(1)} / ${number.number(_wird.length)}',
        ),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        _tile(counted.id),
        300,
        scrollable: find.byType(Scrollable).hitTestable().first,
      );
      expect(
        inTile(
          counted,
          l10n.times(counted.repeat, number.number(counted.repeat)),
        ),
        findsOneWidget,
      );
      expect(
        inTile(
          counted,
          l10n.progressOf(number.number(1), number.number(counted.repeat)),
        ),
        findsOneWidget,
      );
      final texts = tester.widgetList<Text>(
        find.descendant(of: _tile(counted.id), matching: find.byType(Text)),
      );
      expect(texts.every((t) => t.maxLines == null), isTrue);
    });

    testWidgets('a time limit that leaves the dhikr out is lifted', (
      tester,
    ) async {
      final app = TestApp();
      await _complete(app, _kind, [_wird.first]);
      await app.db.saveSelection(
        _day,
        _kind,
        minutes: 3,
        ids: [_wird[0].id, _wird[1].id],
      );
      await _open(tester, app, AppRoutes.session(_kind, at: _wird[5].id));
      final session = _session(tester);
      expect(session.minutes, isNull);
      expect(session.items.length, _wird.length);
      expect(session.index, 5);
      expect(session.items.first.isComplete, isTrue);
    });

    testWidgets('an unknown dhikr is ignored', (tester) async {
      final app = TestApp();
      await _open(tester, app, AppRoutes.session(_kind, at: 'gone'));
      expect(_session(tester).index, 0);
    });

    testWidgets('a finished wird can still be looked through', (tester) async {
      final app = TestApp();
      await _complete(app, _kind, _wird);
      final when = DateTime(2026, 3, 10, 6);
      await app.db.markCompleted(_day, _kind, when);
      final at = _wird.length - 2;
      await _open(tester, app, AppRoutes.session(_kind, at: _wird[at].id));
      expect(_session(tester).finished, isFalse);
      expect(_shown(tester), [_wird[at].id]);
      await tester.tap(_counter);
      await tester.pumpAndSettle();
      expect(_shown(tester), [_wird.last.id]);
      await tester.tap(_counter);
      await tester.pumpAndSettle();
      expect(_session(tester).finished, isTrue);
      expect((await app.db.session(_day, _kind))!.completedAt, when);
    });

    testWidgets('after prayer a finished reading starts over, then goes', (
      tester,
    ) async {
      const kind = WirdKind.afterPrayer;
      final wird = devContent.of(kind);
      final app = TestApp();
      await _complete(app, kind, wird);
      await _open(tester, app, AppRoutes.session(kind, at: wird[2].id));
      final session = _session(tester, kind);
      expect(session.completeCount, 0);
      expect(session.index, 2);
      expect(_shown(tester), [wird[2].id]);
    });
  });

  group('turning pages of a session', () {
    for (final language in AppLanguage.values) {
      testWidgets('the next one lies to the left, ${language.name}', (
        tester,
      ) async {
        final app = TestApp(
          settings: AppSettings(onboarded: true, language: language),
        );
        await _open(tester, app, AppRoutes.session(_kind));
        await _swipe(tester, forward: true);
        await _swipe(tester, forward: true);
        expect(_session(tester).index, 2);
        expect(_shown(tester), [_wird[2].id]);
        await _swipe(tester, forward: false);
        expect(_session(tester).index, 1);
        expect((await app.db.session(_day, _kind))!.currentId, _wird[1].id);
        expect(_session(tester).skippedCount, 0);
        expect(await app.db.countsOf(_day, _kind), isEmpty);

        // The buttons are ordered like the pages.
        final l10n = lookupAppLocalizations(Locale(language.code));
        expect(
          tester.getCenter(find.text(l10n.skip)).dx,
          lessThan(tester.getCenter(find.text(l10n.previous)).dx),
        );
      });
    }

    testWidgets('undo returns to the page of the count', (tester) async {
      final app = TestApp();
      await _open(tester, app, AppRoutes.session(_kind));
      for (var i = 0; i < _wird.first.repeat; i++) {
        await tester.tap(_counter);
        await tester.pump();
      }
      await tester.pumpAndSettle();
      await _swipe(tester, forward: true);
      await _swipe(tester, forward: true);
      expect(_session(tester).index, 3);
      await tester.tap(find.text('تراجع'));
      await tester.pumpAndSettle();
      expect(_session(tester).index, 0);
      expect(_shown(tester), [_wird.first.id]);
      expect((await app.db.session(_day, _kind))!.currentId, _wird.first.id);
    });

    testWidgets('a far jump stores nothing on the way', (tester) async {
      final app = TestApp();
      await _open(tester, app, AppRoutes.session(_kind, at: _wird[9].id));
      await tester.tap(_counter);
      await tester.pumpAndSettle();
      // Past the counted one, if that completed it.
      final from = _session(tester).index;
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.text('السابق'));
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pumpAndSettle();
      expect(_session(tester).index, from - 5);
      expect(_shown(tester), [_wird[from - 5].id]);
      expect(
        (await app.db.session(_day, _kind))!.currentId,
        _wird[from - 5].id,
      );
      await tester.tap(find.text('تراجع'));
      await tester.pumpAndSettle();
      expect(_session(tester).index, 9);
      expect(_shown(tester), [_wird[9].id]);
    });

    testWidgets('the star and memorizing follow the page in view', (
      tester,
    ) async {
      final app = TestApp();
      await _open(tester, app, AppRoutes.session(_kind));
      await _swipe(tester, forward: true);
      await tester.tap(find.byTooltip('ضيف للمفضلة'));
      await tester.pumpAndSettle();
      expect(
        (await app.db.select(app.db.favorites).getSingle()).dhikrId,
        _wird[1].id,
      );
      await tester.tap(find.byTooltip('التوثيق'));
      await tester.pumpAndSettle();
      final memorize = find.descendant(
        of: find.byType(DocumentationSheet),
        matching: find.text('احفظه'),
      );
      await tester.ensureVisible(memorize);
      await tester.pumpAndSettle();
      await tester.tap(memorize);
      await tester.pumpAndSettle();
      expect(
        (await app.db.select(app.db.memoCards).getSingle()).dhikrId,
        _wird[1].id,
      );
      expect(find.text('شيله من الحفظ'), findsOneWidget);
    });
  });

  group('turning pages of a chapter', () {
    const chapter = Chapter.illness;
    final siblings = devContent.inChapter(chapter);
    final route = AppRoutes.dhikr(siblings.first.id, chapter: chapter);

    String shown(WidgetTester tester) =>
        tester.widget<DhikrScreen>(find.byType(DhikrScreen)).dhikr.id;

    Future<void> countAll(WidgetTester tester, Dhikr dhikr) async {
      for (var i = 0; i < dhikr.repeat; i++) {
        await tester.tap(_counter);
        await tester.pump();
      }
    }

    testWidgets('a completed dhikr moves on, and the last one can be redone', (
      tester,
    ) async {
      await _open(tester, TestApp(), route);
      for (final d in siblings) {
        expect(shown(tester), d.id);
        expect(_shown(tester), [d.id]);
        await countAll(tester, d);
        await tester.pump(_moveOn);
        await tester.pumpAndSettle();
        await tester.pump(_moveOn);
      }
      expect(shown(tester), siblings.last.id);
      expect(find.text('اقرأه من الأول'), findsOneWidget);
      await tester.tap(_counter);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(_counter).value, startsWith('٠ '));
    });

    testWidgets('taps right after completing count nothing', (tester) async {
      await _open(tester, TestApp(), route);
      await countAll(tester, siblings.first);
      await tester.tap(_counter);
      await tester.pump(const Duration(milliseconds: 360));
      // Now on the next one, still within the pause.
      await tester.tap(_counter);
      await tester.pumpAndSettle();
      expect(shown(tester), siblings[1].id);
      expect(tester.getSemantics(_counter).value, startsWith('٠ '));
      await tester.pump(_moveOn);
    });

    testWidgets('with manual advance it waits for "next"', (tester) async {
      await _open(
        tester,
        TestApp(
          settings: const AppSettings(onboarded: true, autoAdvance: false),
        ),
        route,
      );
      await countAll(tester, siblings.first);
      await tester.pump(const Duration(seconds: 1));
      expect(shown(tester), siblings.first.id);
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      expect(shown(tester), siblings[1].id);
    });

    testWidgets('moving by hand cancels the move by itself', (tester) async {
      await _open(tester, TestApp(), route);
      await countAll(tester, siblings.first);
      await tester.tap(find.text('الذكر اللي بعده'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(shown(tester), siblings[1].id);

      await countAll(tester, siblings[1]);
      await _swipe(tester, forward: false);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(shown(tester), siblings.first.id);
    });

    testWidgets('leaving cancels the move, and back leads out', (tester) async {
      final router = await _open(tester, TestApp(), route);
      await _swipe(tester, forward: true);
      expect(shown(tester), siblings[1].id);
      await countAll(tester, siblings[1]);
      router.pop();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(DhikrScreen), findsNothing);
      expect(router.canPop(), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the star follows the page in view', (tester) async {
      final app = TestApp();
      await _open(tester, app, route);
      await _swipe(tester, forward: true);
      await tester.tap(find.byTooltip('ضيف للمفضلة'));
      await tester.pumpAndSettle();
      expect(
        (await app.db.select(app.db.favorites).getSingle()).dhikrId,
        siblings[1].id,
      );
    });
  });
}
