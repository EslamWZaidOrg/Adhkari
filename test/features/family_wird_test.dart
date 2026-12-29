import 'dart:io';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/wird_code.dart';
import 'package:adhkari/features/my_wird/my_wird_screen.dart';
import 'package:adhkari/features/my_wird/received_wird_screen.dart';
import 'package:adhkari/features/my_wird/send_wird_sheet.dart';
import 'package:adhkari/features/my_wird/wird_qr.dart';
import 'package:adhkari/features/onboarding/onboarding_screen.dart';
import 'package:adhkari/features/reminders/reminder_ask.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/features/suggestions/welcome_dialog.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

const _page = 'https://example.org/adhkari';
final _ar = lookupAppLocalizations(const Locale('ar'));

class _LinkedApp extends TestApp {
  _LinkedApp({super.settings});

  @override
  List<Override> get overrides => [
    ...super.overrides,
    appLinkProvider.overrideWithValue(_page),
  ];
}

void main() {
  final morning = devContent.of(WirdKind.morning);
  final a = morning[0];
  final b = morning[1];
  final c = morning[2];
  final code = encodeWirdCode([
    (id: a.id, times: 5),
    (id: b.id, times: 9),
    (id: 'hadith-9999999', times: 2),
  ], name: 'بيتنا')!;

  Future<List<(String, int)>> stored(TestApp app) async => [
    for (final i in await app.db.myWird()) (i.dhikrId, i.times),
  ];

  void tall(WidgetTester tester) {
    tester.view.physicalSize = const Size(412, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  GoRouterHandle router(WidgetTester tester) => GoRouterHandle(
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first)),
  );

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Another app hands [text] to the running app.
  Future<void> handOver(WidgetTester tester, TestApp app, String text) async {
    app.platform.incoming = text;
    app.platform.onIncoming!();
    await tester.pumpAndSettle();
  }

  /// The way to type a code comes after the last card of the wird.
  Future<void> showFooter(WidgetTester tester, AppLocalizations l10n) async {
    await tester.scrollUntilVisible(
      find.text(l10n.familyEnterCode),
      200,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.pumpAndSettle();
  }

  Finder filled(String text) => find.widgetWithText(FilledButton, text);

  group('sending', () {
    Future<void> openSend(WidgetTester tester, TestApp app) async {
      tall(tester);
      await app.db.addToMyWird([(a.id, 5), (b.id, 9)]);
      await app.pump(tester);
      router(tester).push(AppRoutes.myWird);
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip(_ar.myWirdShare));
      await tap(tester, find.text(_ar.familySendReady));
    }

    testWidgets('the message carries the name and the code, no words', (
      tester,
    ) async {
      final app = TestApp();
      await openSend(tester, app);
      expect(find.byType(WirdShareSheet), findsNothing);
      await tester.enterText(find.byType(TextField), 'بيتنا');
      await tester.pumpAndSettle();
      await tap(tester, filled(_ar.familySend));
      final text = app.platform.shared!;
      expect(text, contains('«بيتنا»'));
      expect(text, contains(_ar.familyMessageHow));
      expect(text, isNot(contains('http')));
      expect(text, isNot(contains(a.text)));
      expect(text.split('\n').last, startsWith(wirdCodeMarker));
      final wird = findWirdCode(text) as SharedWird;
      expect(wird.name, 'بيتنا');
      expect(wird.entries, [(id: a.id, times: 5), (id: b.id, times: 9)]);
      // Nothing about the wird changed, and the name is not kept.
      expect(await stored(app), [(a.id, 5), (b.id, 9)]);
    });

    testWidgets('with a public page, the message has its link', (tester) async {
      final app = _LinkedApp();
      await openSend(tester, app);
      await tap(tester, filled(_ar.familySend));
      final sent = findWirdCode(app.platform.shared!) as SharedWird;
      expect(sent.entries, hasLength(2));
      expect(app.platform.shared, contains('$_page/#w='));
      await tap(tester, find.text(_ar.familyShowQr));
      expect(find.byType(WirdQr), findsOneWidget);
      expect(find.text(_ar.familyQrNoteLink), findsOneWidget);
    });

    testWidgets('a QR code and a copied code, without any link', (
      tester,
    ) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      final app = TestApp();
      await openSend(tester, app);
      expect(find.byType(WirdQr), findsNothing);
      await tap(tester, find.text(_ar.familyShowQr));
      expect(find.byType(WirdQr), findsOneWidget);
      expect(find.text(_ar.familyQrNoteApp), findsOneWidget);
      await tap(tester, find.text(_ar.familyCopyCode));
      expect(decodeWirdCode(copied!), isA<SharedWird>());
      expect(find.text(_ar.familyCodeCopied), findsOneWidget);
    });

    testWidgets('says so when nothing can take the message', (tester) async {
      final app = TestApp();
      app.platform.canShare = false;
      await openSend(tester, app);
      await tap(tester, filled(_ar.familySend));
      expect(find.text(_ar.familySendFailed), findsOneWidget);
    });

    test('a QR code is only made when a camera could read it', () {
      expect(wirdQrImage('a' * maxWirdQrLength), isNotNull);
      expect(wirdQrImage('a' * (maxWirdQrLength + 1)), isNull);
    });
  });

  group('receiving', () {
    void expectPreview() {
      expect(find.byType(ReceivedWirdScreen), findsOneWidget);
      expect(find.text(_ar.familyReceived), findsOneWidget);
      expect(find.text('بيتنا'), findsOneWidget);
    }

    testWidgets('a link that starts the app opens the preview, and nothing '
        'covers it or is saved', (tester) async {
      tall(tester);
      final app = TestApp(welcome: true, ask: true);
      app.platform.incoming = '$wirdCodeScheme$code';
      await app.pump(tester);
      expectPreview();
      expect(find.byType(WelcomeDialog), findsNothing);
      expect(find.byType(ReminderAskSheet), findsNothing);
      // The two that the app has, as its own records with the sender's times.
      expect(find.textContaining(a.words.first), findsWidgets);
      expect(find.text(_ar.times(5, '٥')), findsOneWidget);
      expect(find.text(_ar.times(9, '٩')), findsOneWidget);
      expect(find.text(_ar.familyMissing(1, '١')), findsOneWidget);
      expect(await stored(app), isEmpty);
      await tap(tester, find.byType(BackButton));
      expect(find.byType(ReceivedWirdScreen), findsNothing);
    });

    testWidgets('a shared message while the app runs', (tester) async {
      tall(tester);
      final app = TestApp();
      await app.pump(tester);
      await handOver(
        tester,
        app,
        composeWirdMessage(_ar, code: code, name: 'بيتنا', page: _page),
      );
      expectPreview();
      // A second one takes the place of the first, on one screen.
      await handOver(tester, app, encodeWirdCode([(id: c.id, times: 1)])!);
      expect(find.text('بيتنا'), findsNothing);
      await tap(tester, find.byType(BackButton));
      expect(find.byType(ReceivedWirdScreen), findsNothing);
    });

    testWidgets('a pasted message, from the empty wird screen', (tester) async {
      tall(tester);
      var reads = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method != 'Clipboard.getData') return null;
          reads++;
          return {'text': 'سلام\n$wirdCodeMarker$code'};
        },
      );
      final app = TestApp();
      await app.pump(tester);
      router(tester).push(AppRoutes.myWird);
      await tester.pumpAndSettle();
      await tap(tester, find.text(_ar.familyEnterCode));
      expect(reads, 0);
      await tap(tester, find.text(_ar.familyPaste));
      expect(reads, 1);
      expectPreview();
      expect(find.byType(WirdCodeSheet), findsNothing);
    });

    testWidgets('a typed code, and a wrong one, from the list', (tester) async {
      tall(tester);
      final app = TestApp();
      await app.db.addToMyWird([(c.id, 1)]);
      await app.pump(tester);
      router(tester).push(AppRoutes.myWird);
      await tester.pumpAndSettle();
      await showFooter(tester, _ar);
      await tap(tester, find.text(_ar.familyEnterCode));
      await tester.enterText(find.byType(TextField), 'hello');
      await tester.pumpAndSettle();
      await tap(tester, filled(_ar.familyOpen));
      expect(find.text(_ar.familyErrorNotFound), findsOneWidget);
      await tester.enterText(find.byType(TextField), code);
      await tester.pumpAndSettle();
      await tap(tester, filled(_ar.familyOpen));
      expectPreview();
    });

    testWidgets('it waits for the introduction', (tester) async {
      tall(tester);
      final app = TestApp(settings: const AppSettings(), ask: true);
      app.platform.incoming = code;
      await app.pump(tester);
      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.byType(ReceivedWirdScreen), findsNothing);
      await tap(tester, find.text(_ar.next));
      await tap(tester, find.text(_ar.notNow));
      await tap(tester, filled(_ar.start));
      expectPreview();
      expect(find.byType(ReminderAskSheet), findsNothing);
    });

    testWidgets('a text without a wird says so and leads nowhere', (
      tester,
    ) async {
      final app = TestApp();
      app.platform.incoming = 'https://example.org/somewhere adhkari://session';
      await app.pump(tester);
      expect(find.byType(ReceivedWirdScreen), findsOneWidget);
      expect(find.text(_ar.familyErrorNotFound), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a wird of adhkar this version does not have', (tester) async {
      final app = TestApp();
      app.platform.incoming = encodeWirdCode([(id: 'new-one', times: 2)])!;
      await app.pump(tester);
      expect(find.text(_ar.familyNoneKnown), findsOneWidget);
      expect(find.text(_ar.familySave), findsNothing);
    });
  });

  group('saving', () {
    Future<TestApp> received(
      WidgetTester tester, {
      List<(String, int)> mine = const [],
    }) async {
      tall(tester);
      final app = TestApp();
      await app.db.addToMyWird(mine);
      app.platform.incoming = code;
      await app.pump(tester);
      return app;
    }

    testWidgets('into an empty wird, then start', (tester) async {
      final app = await received(tester);
      await tap(tester, filled(_ar.familySave));
      expect(await stored(app), [(a.id, 5), (b.id, 9)]);
      expect(find.text(_ar.familySaved), findsOneWidget);
      await tap(tester, filled(_ar.start));
      expect(find.byType(MyWirdReadingScreen), findsOneWidget);
    });

    testWidgets('add to mine without twice, and undo', (tester) async {
      final app = await received(tester, mine: [(c.id, 1), (a.id, 2)]);
      expect(await stored(app), [(c.id, 1), (a.id, 2)]);
      await tap(tester, filled(_ar.familyAdd('١')));
      // Mine keeps its own number of times.
      expect(await stored(app), [(c.id, 1), (a.id, 2), (b.id, 9)]);
      await tap(tester, find.text(_ar.undo));
      expect(await stored(app), [(c.id, 1), (a.id, 2)]);
      expect(filled(_ar.familyAdd('١')), findsOneWidget);
    });

    testWidgets('replace asks first, and undo puts all back', (tester) async {
      final app = await received(tester, mine: [(c.id, 1), ('gone', 4)]);
      await tap(tester, find.text(_ar.familyReplace));
      await tap(tester, find.text(_ar.cancel));
      expect(await stored(app), [(c.id, 1), ('gone', 4)]);
      await tap(tester, find.text(_ar.familyReplace));
      await tap(tester, find.text(_ar.familyReplaceConfirm));
      expect(await stored(app), [(a.id, 5), (b.id, 9)]);
      await tap(tester, find.text(_ar.undo));
      expect(await stored(app), [(c.id, 1), ('gone', 4)]);
    });

    testWidgets('nothing new to add', (tester) async {
      await received(tester, mine: [(b.id, 1), (a.id, 2)]);
      expect(
        tester.widget<FilledButton>(filled(_ar.familyAllMine)).onPressed,
        isNull,
      );
    });
  });

  test('the manifest takes wird links and shared text', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android:name=".IncomingActivity"'));
    expect(manifest, contains('android:scheme="adhkari" android:host="wird"'));
    expect(manifest, contains('android.intent.category.BROWSABLE'));
    expect(manifest, contains('android.intent.action.SEND'));
    expect(manifest, contains('android:mimeType="text/plain"'));
    expect(manifest, isNot(contains('android.permission.CAMERA')));
    expect(manifest, isNot(contains('android.permission.INTERNET')));
    expect(wirdCodeScheme, 'adhkari://wird/');
  });

  for (final language in AppLanguage.values) {
    testWidgets('every step fits a small phone at 200% text, '
        '${language.name}', (tester) async {
      useSmallScreen(tester, textScale: 2);
      final l10n = lookupAppLocalizations(language.locale);
      final app = _LinkedApp(
        settings: AppSettings(
          onboarded: true,
          seniorMode: true,
          language: language,
        ),
      );
      await app.db.addToMyWird([(c.id, 3)]);
      await app.pump(tester);

      Future<void> scroll() async {
        final list = find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axis == Axis.vertical,
            )
            .hitTestable();
        for (var i = 0; i < 12 && list.evaluate().isNotEmpty; i++) {
          await tester.drag(list.last, const Offset(0, -250));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      }

      Future<void> close() async {
        Navigator.of(tester.element(find.byType(BottomSheet))).pop();
        await tester.pumpAndSettle();
      }

      router(tester).push(AppRoutes.myWird);
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip(l10n.myWirdShare));
      expect(tester.takeException(), isNull);
      await tap(tester, find.text(l10n.familySendReady));
      await tap(tester, find.text(l10n.familyShowQr));
      expect(tester.takeException(), isNull);
      await scroll();
      await close();
      await showFooter(tester, l10n);
      await tap(tester, find.text(l10n.familyEnterCode));
      expect(tester.takeException(), isNull);
      await close();
      await handOver(tester, app, code);
      expect(tester.takeException(), isNull);
      await tap(tester, find.text(l10n.familyReplace));
      expect(tester.takeException(), isNull);
      await tap(tester, find.text(l10n.familyReplaceConfirm));
      await scroll();
      await handOver(tester, app, 'nothing');
      expect(tester.takeException(), isNull);
      await scroll();
    });
  }

  for (final (name, incoming) in [('preview', code), ('error', 'nothing')]) {
    testWidgets('$name: labels, touch targets and contrast', (tester) async {
      tester.view.physicalSize = const Size(600, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      for (final s in const [
        AppSettings(onboarded: true, themeMode: ThemeMode.light),
        AppSettings(onboarded: true, themeMode: ThemeMode.dark),
        AppSettings(onboarded: true, language: AppLanguage.english),
      ]) {
        final app = TestApp(settings: s);
        await app.db.addToMyWird([(c.id, 3)]);
        app.platform.incoming = incoming;
        await app.pump(tester);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await app.kill(tester);
      }
      semantics.dispose();
    });
  }
}

class GoRouterHandle {
  GoRouterHandle(this.container);

  final ProviderContainer container;

  void push(String route) =>
      container.read(routerProvider).push(route).ignore();
}
