import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_screen.dart';
import 'package:adhkari/features/dhikr/share_text.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

final _counter = find.byKey(const ValueKey('counter'));

Future<GoRouter> _open(WidgetTester tester, TestApp app, String route) async {
  await app.pump(tester);
  final router = ProviderScope.containerOf(
    tester.element(find.byType(NavigationBar)),
  ).read(routerProvider);
  router.push(route).ignore();
  await tester.pumpAndSettle();
  return router;
}

/// The text of the clipboard, filled by the app during the test.
List<String> _fakeClipboard(WidgetTester tester) {
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return copied;
}

void main() {
  setUpAll(loadAppFonts);

  group('shared text', () {
    test('keeps every record exactly as it is', () {
      for (final d in devContent.adhkar) {
        final text = composeShareText(d, appName: 'app', source: d.source);
        final grade = gradeLineOf(d);
        expect(
          text,
          [
            ?d.textBefore,
            d.text,
            '',
            ?d.source,
            if (grade.isNotEmpty) grade,
            'app',
          ].join('\n'),
          reason: d.id,
        );
      }
    });

    test('puts the references before the source', () {
      final d = devContent.adhkar.firstWhere((d) => d.isQuran);
      final text = composeShareText(d, appName: 'app', references: ['ref']);
      expect(text, contains('${d.text}\n\nref\n'));
      expect(text, endsWith('\napp'));
    });
  });

  group('copy and share', () {
    final chapter = Chapter.distress;
    final dhikr = devContent.inChapter(chapter).first;
    final route = AppRoutes.dhikr(dhikr.id);
    // The test content is not reviewed, and the shared text must say so.
    String expected() => composeShareText(
      dhikr,
      appName: 'أذكاري',
      warning: 'لم يُراجع',
      source: dhikr.source,
    );

    testWidgets('copy says so, then offers to copy again', (tester) async {
      final copied = _fakeClipboard(tester);
      await _open(tester, TestApp(), route);
      await tester.tap(find.text('نسخ'));
      await tester.pump();
      expect(copied, [expected()]);
      expect(find.text('اتنسخ'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('نسخ'), findsOneWidget);
    });

    testWidgets('share hands the same text to the phone', (tester) async {
      final app = TestApp();
      await _open(tester, app, route);
      await tester.tap(find.text('مشاركة'));
      await tester.pumpAndSettle();
      expect(app.platform.shared, expected());

      app.platform.canShare = false;
      await tester.tap(find.text('مشاركة'));
      await tester.pumpAndSettle();
      expect(find.textContaining('مقدرناش نفتح المشاركة'), findsOneWidget);
    });

    testWidgets('a session offers both with the documentation', (tester) async {
      final app = TestApp();
      await _open(tester, app, AppRoutes.session(WirdKind.morning));
      await tester.tap(find.byTooltip('التوثيق'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('مشاركة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('مشاركة'));
      await tester.pumpAndSettle();
      final first = devContent.of(WirdKind.morning).first;
      expect(app.platform.shared, startsWith(first.textBefore ?? first.text));
    });
  });

  group('moving through a chapter', () {
    const chapter = Chapter.illness;
    final siblings = devContent.inChapter(chapter);

    Dhikr shown(WidgetTester tester) =>
        tester.widget<DhikrScreen>(find.byType(DhikrScreen)).dhikr;

    testWidgets('next and previous, and back leaves the chapter at once', (
      tester,
    ) async {
      final router = await _open(
        tester,
        TestApp(),
        AppRoutes.dhikr(siblings.first.id, chapter: chapter),
      );
      TextButton button(String label) => tester.widget<TextButton>(
        find.ancestor(of: find.text(label), matching: find.byType(TextButton)),
      );
      expect(button('الذكر اللي قبله').onPressed, isNull);
      for (final d in siblings.skip(1)) {
        await tester.tap(find.text('الذكر اللي بعده'));
        await tester.pumpAndSettle();
        expect(shown(tester).id, d.id);
      }
      expect(button('الذكر اللي بعده').onPressed, isNull);
      await tester.tap(find.text('الذكر اللي قبله'));
      await tester.pumpAndSettle();
      expect(shown(tester).id, siblings[siblings.length - 2].id);

      router.pop();
      await tester.pumpAndSettle();
      expect(find.byType(DhikrScreen), findsNothing);
      expect(router.canPop(), isFalse);
    });

    testWidgets('each dhikr keeps its own count while the screen is open', (
      tester,
    ) async {
      // The first counted one that has a dhikr after it.
      final at = siblings.indexWhere((d) => d.repeat > 1);
      expect(at, lessThan(siblings.length - 1));
      await _open(
        tester,
        TestApp(),
        AppRoutes.dhikr(siblings[at].id, chapter: chapter),
      );
      final empty = tester.getSemantics(_counter).value;
      await tester.tap(_counter);
      await tester.pumpAndSettle();
      final counted = tester.getSemantics(_counter).value;
      expect(counted, isNot(empty));
      await tester.tap(find.text('الذكر اللي بعده'));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(_counter).value, startsWith('٠ '));
      await tester.tap(find.text('الذكر اللي قبله'));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(_counter).value, counted);
    });

    testWidgets('without a chapter there is nothing to move to', (
      tester,
    ) async {
      await _open(tester, TestApp(), AppRoutes.dhikr(siblings.first.id));
      expect(find.text('الذكر اللي بعده'), findsNothing);
    });
  });

  testWidgets('a long text fades only where there is more to read', (
    tester,
  ) async {
    useSmallScreen(tester, textScale: 2);
    final long = devContent.adhkar.reduce(
      (a, b) => a.text.length >= b.text.length ? a : b,
    );
    await _open(
      tester,
      TestApp(settings: const AppSettings(onboarded: true)),
      AppRoutes.dhikr(long.id),
    );
    final top = find.byKey(const ValueKey('fade-top'));
    final bottom = find.byKey(const ValueKey('fade-bottom'));
    expect(top, findsNothing);
    expect(bottom, findsOneWidget);
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).hitTestable().first)
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(top, findsOneWidget);
    expect(bottom, findsNothing);
  });
}
