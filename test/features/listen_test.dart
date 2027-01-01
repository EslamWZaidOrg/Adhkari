import 'dart:io';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/recitation.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/listen/downloads.dart';
import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/features/listen/mini_player.dart';
import 'package:adhkari/features/listen/player_sheet.dart';
import 'package:adhkari/features/listen/reciter_avatar.dart';
import 'package:adhkari/features/listen/recitation_controller.dart';
import 'package:adhkari/features/quran/quran_reader_screen.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/features/remote/remote_store.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';
import '../support/library.dart';
import '../support/remote.dart';

const _channel = MethodChannel('adhkari/audio');

/// The player of the phone, as far as the app can tell.
class _Player {
  _Player(this.tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
      call,
    ) async {
      calls.add((call.method, call.arguments));
      return switch (call.method) {
        'play' => _play(call.arguments as Map),
        'position' => position,
        'duration' => 11000,
        _ => null,
      };
    });
  }

  final WidgetTester tester;
  final calls = <(String, Object?)>[];
  int position = 0;
  int token = 0;

  bool _play(Map<Object?, Object?> arguments) {
    token = arguments['token']! as int;
    position = arguments['position']! as int;
    return true;
  }

  List<Object?> of(String method) => [
    for (final (name, arguments) in calls)
      if (name == method) arguments,
  ];

  /// A word from the phone to Dart.
  Future<void> say(String method, Object arguments) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      _channel.name,
      _channel.codec.encodeMethodCall(MethodCall(method, arguments)),
      (_) {},
    );
    await tester.pump();
  }

  Future<void> at(int ms) async {
    position = ms;
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
  }
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first));

Future<void> _go(WidgetTester tester, String route) async {
  _container(tester).read(routerProvider).go(route);
  await tester.pumpAndSettle();
}

Future<_Player> _open(
  WidgetTester tester,
  TestApp app, [
  String route = AppRoutes.listen,
]) async {
  final player = _Player(tester);
  app.recitations.timings = sampleTimings;
  await app.pump(tester);
  await _go(tester, route);
  return player;
}

/// Surah 112, four verses, like the recorded times.
Future<void> _start(WidgetTester tester, {int verse = 1}) async {
  await _container(tester)
      .read(recitationProvider.notifier)
      .start(surah: 112, verse: verse);
  await tester.pumpAndSettle();
}

Recitation? _now(WidgetTester tester) =>
    _container(tester).read(recitationProvider);

/// Ends the sound, and with it the timers that a test may not leave behind.
Future<void> _stop(WidgetTester tester) async {
  _container(tester).read(recitationProvider.notifier).stop();
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('from the Quran tab to a surah with its mini player', (
    tester,
  ) async {
    final app = TestApp();
    final player = await _open(tester, app, AppRoutes.quran);
    await tester.tap(find.byTooltip('استمع للقرآن'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('الفاتحة'));
    await tester.pumpAndSettle();
    final play = player.of('play').single! as Map;
    expect(play['kind'], 'url');
    expect(play['value'], endsWith('/001.mp3'));
    expect(find.byType(MiniPlayer), findsOneWidget);
    expect((player.of('media').last! as Map)['playing'], isTrue);

    await tester.tap(find.byTooltip('إيقاف مؤقت'));
    await tester.pumpAndSettle();
    expect(player.of('pause'), hasLength(1));
    expect((player.of('media').last! as Map)['playing'], isFalse);

    await tester.tap(find.byTooltip('اقفل المشغّل'));
    await tester.pumpAndSettle();
    expect(find.byType(MiniPlayer), findsNothing);
    expect(player.of('media').last, isNull);
    expect(player.of('stop'), isNotEmpty);
  });

  testWidgets('follows the verse, and the buttons outside work', (
    tester,
  ) async {
    final app = TestApp();
    final player = await _open(tester, app);
    await _start(tester, verse: 2);
    expect((player.of('play').single! as Map)['position'], 2168);
    expect(
      _container(tester).read(playingVerseProvider),
      const VerseRef(112, 2),
    );
    await player.at(4300);
    expect(_now(tester)!.verse, 3);

    await player.say('command', 'pause');
    expect(_now(tester)!.phase, RecitationPhase.paused);
    await player.say('command', 'play');
    expect(_now(tester)!.playing, isTrue);
    // Headphones pulled out, or a call.
    await player.say('state', {'token': player.token, 'state': 'paused'});
    expect(_now(tester)!.phase, RecitationPhase.paused);
    await _stop(tester);
  });

  testWidgets('goes on to the next surah unless told not to', (tester) async {
    final app = TestApp();
    final player = await _open(tester, app);
    await _start(tester);
    await player.say('state', {'token': player.token, 'state': 'completed'});
    await tester.pumpAndSettle();
    expect(_now(tester)!.surah.number, 113);

    _container(tester)
        .read(recitationProvider.notifier)
        .setSleep(sleepAtSurahEnd);
    await player.say('state', {'token': player.token, 'state': 'completed'});
    await tester.pumpAndSettle();
    expect(_now(tester), isNull);
  });

  testWidgets('the sleep timer pauses', (tester) async {
    final app = TestApp();
    await _open(tester, app);
    await _start(tester);
    _container(tester).read(recitationProvider.notifier).setSleep(10);
    await tester.pump(const Duration(minutes: 10, seconds: 1));
    expect(_now(tester)!.phase, RecitationPhase.paused);
    await _stop(tester);
  });

  testWidgets('memorizing repeats each verse, with a silence to repeat in', (
    tester,
  ) async {
    final app = TestApp(
      settings: const AppSettings(
        onboarded: true,
        quranLayout: QuranLayout.flow,
      ),
    );
    final player = await _open(
      tester,
      app,
      AppRoutes.quranRead(const VerseRef(112, 1)),
    );
    await tester.tapOnText(
      find.textRange.ofSubstring(testQuran.verse(const VerseRef(112, 1))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ردّد معايا من هنا'));
    await tester.pumpAndSettle();
    expect(find.byType(RepeatPanel), findsOneWidget);
    // Verses 1 to 2, once each.
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('قلّل: كل آية كام مرة'));
      await tester.pump();
    }
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('قلّل: إلى الآية'));
      await tester.pump();
    }
    await tester.ensureVisible(find.byType(Switch).last);
    await tester.tap(find.byType(Switch).last);
    await tester.pump();
    await tester.ensureVisible(find.text('ابدأ'));
    await tester.tap(find.text('ابدأ'));
    await tester.pumpAndSettle();
    expect(find.byType(QuranReaderScreen), findsOneWidget);
    expect(find.byType(MiniPlayer), findsOneWidget);
    expect((player.of('play').single! as Map)['position'], 110);

    // The end of verse 1: back to its start without sound.
    await player.at(2100);
    expect(_now(tester)!.step!.silent, isTrue);
    expect(player.of('volume').last, 0);
    expect(player.of('seek').last, 110);
    await player.at(200);
    await player.at(2100);
    // Verse 2 follows on, with sound and without a jump.
    expect(_now(tester)!.verse, 2);
    expect(player.of('volume').last, 1);
    expect(player.of('seek'), hasLength(1));
    await player.at(4200);
    await player.at(2200);
    await player.at(4200);
    expect(_now(tester), isNull);
  });

  testWidgets('the player goes to the verse being recited', (tester) async {
    final app = TestApp();
    final player = await _open(tester, app);
    await _start(tester, verse: 2);

    // From the small player.
    await tester.tap(find.byTooltip('روح للآية اللي بتتقري'));
    await tester.pumpAndSettle();
    expect(find.byType(QuranReaderScreen), findsOneWidget);
    expect(
      tester.widget<QuranReaderScreen>(find.byType(QuranReaderScreen)).ayah,
      2,
    );

    // From the full one, with the reader already open.
    await player.at(4300);
    await tester.tap(
      find
          .descendant(
            of: find.byType(MiniPlayer),
            matching: find.byType(InkWell),
          )
          .first,
    );
    await tester.pumpAndSettle();
    // The name, the controls, the reciter, repeating, then the speed.
    final tops = [
      for (final finder in [
        find.byTooltip('الآية اللي بعدها'),
        find.text('روح للآية اللي بتتقري'),
        find.text('ردّد معايا'),
        find.text('1.25×'),
      ])
        tester.getCenter(finder).dy,
    ];
    expect(tops, orderedEquals([...tops]..sort()));
    final speeds = [
      for (final speed in recitationSpeeds)
        tester.getCenter(find.text('$speed×')).dy,
    ];
    expect(speeds.toSet(), hasLength(1));
    await tester.tap(find.text('روح للآية اللي بتتقري'));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerPanel), findsNothing);
    expect(
      tester.widget<QuranReaderScreen>(find.byType(QuranReaderScreen)).ayah,
      3,
    );
    await _stop(tester);
  });

  testWidgets('the players show the time, and a drag goes there', (
    tester,
  ) async {
    final app = TestApp();
    final player = await _open(tester, app);
    await _start(tester, verse: 2);
    await player.at(4300);
    final line = tester.widget<LinearProgressIndicator>(
      find.descendant(
        of: find.byType(MiniPlayer),
        matching: find.byType(LinearProgressIndicator),
      ),
    );
    expect(line.value, closeTo(4300 / 11000, 0.001));
    // The system player is given the length the verses tell, for a file whose
    // own length the phone cannot say.
    final last = VerseTimings.parse(sampleTimings, verses: 4)!.endOf(4);
    expect((player.of('media').last! as Map)['duration'], last.inMilliseconds);

    await tester.tap(
      find
          .descendant(
            of: find.byType(MiniPlayer),
            matching: find.byType(InkWell),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('٠:٠٤'), findsOneWidget);
    expect(find.text('٠:١١'), findsOneWidget);
    // Let go near the end of a bar that fills from the right.
    final bar = tester.getRect(find.byType(Slider));
    await tester.drag(find.byType(Slider), Offset(-bar.width, 0));
    await tester.pumpAndSettle();
    expect(player.of('seek').last, 11000);
    expect(_now(tester)!.verse, 4);

    // The bar of the system player.
    await player.say('seekTo', 1000);
    await tester.pumpAndSettle();
    expect(player.of('seek').last, 1000);
    expect(_now(tester)!.verse, 1);
    await _stop(tester);
  });

  testWidgets('nothing of the time is shown before it is known', (
    tester,
  ) async {
    final app = TestApp();
    await _open(tester, app);
    app.recitations.offline = true;
    await _start(tester);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await tester.tap(
      find
          .descendant(
            of: find.byType(MiniPlayer),
            matching: find.byType(InkWell),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNothing);
    expect(find.textContaining('مفيش نت'), findsWidgets);
    await _stop(tester);
  });

  testWidgets('the surahs are searched by name and number', (tester) async {
    final app = TestApp();
    await _open(tester, app);
    await tester.enterText(find.byType(TextField), 'الكهف');
    await tester.pumpAndSettle();
    expect(find.text('١٨. الكهف'), findsOneWidget);
    expect(find.textContaining('الفاتحة'), findsNothing);
    await tester.enterText(find.byType(TextField), '٢');
    await tester.pumpAndSettle();
    expect(find.textContaining('البقرة'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.textContaining('مفيش نتايج'), findsOneWidget);
  });

  testWidgets('the server gives a reciter a picture', (tester) async {
    final library = TestLibrary();
    final url = '$testLibrary/media/${sha256.convert(dot)}.png';
    final app = TestApp(extra: library.overrides);
    await app.db.writeValue(
      remoteAppKey,
      StoredRemote(
        body: '{"schema":1,"reciters":{"92":"$url"}}',
        answered: app.now,
      ).encode(),
    );
    await _open(tester, app, AppRoutes.listenReciters);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    final picture = find.byWidgetPredicate(
      (w) => switch (w) {
        // The avatar decodes at its own size, which wraps the provider.
        Image(image: ResizeImage(imageProvider: MemoryImage())) => true,
        _ => false,
      },
    );
    expect(picture, findsOneWidget);
    expect(
      tester
          .widget<ReciterAvatar>(
            find.ancestor(of: picture, matching: find.byType(ReciterAvatar)),
          )
          .reciter,
      92,
    );
  });

  testWidgets('without a connection it says so, and offers what is here', (
    tester,
  ) async {
    final app = TestApp();
    app.recitations.offline = true;
    final player = await _open(tester, app);
    await _start(tester);
    expect(player.of('play'), isEmpty);
    expect(
      find.text('مفيش نت دلوقتي. اللي نزّلته تقدر تسمعه عادي.'),
      findsWidgets,
    );
    expect(find.text('المحفوظ على موبايلك'), findsOneWidget);
    await _stop(tester);
  });

  testWidgets('a downloaded surah plays from the phone', (tester) async {
    final folder = Directory.systemTemp.createTempSync('recitations');
    addTearDown(() => folder.deleteSync(recursive: true));
    File('${folder.path}/118/112.mp3')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync([1]);
    File('${folder.path}/118/112.json').writeAsStringSync(sampleTimings);
    final app = TestApp()..downloadsDir = folder;
    app.recitations.offline = true;
    final player = await _open(tester, app);
    await _start(tester);
    expect((player.of('play').single! as Map)['kind'], 'file');
    expect(_now(tester)!.followed, isTrue);
    expect(app.recitations.asked, isEmpty);
    await _stop(tester);
  });

  testWidgets('a download that stopped does not claim to go on', (
    tester,
  ) async {
    final folder = Directory.systemTemp.createTempSync('recitations');
    addTearDown(() => folder.deleteSync(recursive: true));
    final app = TestApp()..downloadsDir = folder;
    app.recitations.offline = true;
    await _open(tester, app);
    final reading = (await _container(
      tester,
    ).read(recitationCatalogProvider.future)).fallback;
    await _container(tester).read(downloadsProvider.notifier).add(reading, [1]);
    await _go(tester, AppRoutes.listenDownloads);
    expect(find.text('كمّل التنزيل'), findsOneWidget);
    expect(find.text('التنزيل وقف'), findsOneWidget);
    expect(find.textContaining('بتتنزّل'), findsNothing);
  });

  testWidgets('the size is said before a download', (tester) async {
    final app = TestApp();
    app.recitations.file = List.filled(3 * 1024 * 1024, 0);
    await _open(tester, app);
    await tester.tap(find.byTooltip('نزّل سورة ${testQuran.surah(1).name}'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ميجا تقريباً'), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
  });

  testWidgets('a reciter is searched, favored and chosen', (tester) async {
    final app = TestApp();
    await _open(tester, app);
    await tester.tap(find.textContaining('القارئ'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'العفاسي');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('ضيفه للمفضلة').first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('العفاسي').last);
    await tester.pumpAndSettle();
    // The list stays, says whose voice comes and marks the chosen one.
    expect(find.textContaining('هتسمع بصوت'), findsOneWidget);
    expect(find.text('مختار'), findsOneWidget);
    final prefs = await readRecitationPrefs(app.db);
    expect(prefs.reading, 123);
    expect(prefs.favorites, {123});
  });

  testWidgets('switched off, there is nothing to listen to', (tester) async {
    final app = TestApp(
      extra: <Override>[recitationsEnabledProvider.overrideWithValue(false)],
    );
    await app.pump(tester);
    await _go(tester, AppRoutes.quran);
    expect(find.byTooltip('استمع للقرآن'), findsNothing);
    await _go(tester, AppRoutes.listen);
    expect(find.byTooltip('استمع للقرآن'), findsNothing);
    expect(find.text('المحفوظ على موبايلك'), findsNothing);
  });

  for (final language in AppLanguage.values) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      for (final senior in [false, true]) {
        testWidgets('fits a small screen with large text: '
            '${language.code}, ${mode.name}, senior $senior', (tester) async {
          useSmallScreen(tester, textScale: 2);
          final folder = Directory.systemTemp.createTempSync('recitations');
          addTearDown(() => folder.deleteSync(recursive: true));
          File('${folder.path}/118/112.mp3')
            ..parent.createSync(recursive: true)
            ..writeAsBytesSync([1]);
          File('${folder.path}/118/113.mp3.part').writeAsBytesSync([1]);
          final app = TestApp(
            settings: AppSettings(
              onboarded: true,
              language: language,
              themeMode: mode,
              seniorMode: senior,
            ),
          )..downloadsDir = folder;
          final player = await _open(tester, app);
          final handle = tester.ensureSemantics();

          Future<void> check() async {
            expect(tester.takeException(), isNull);
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
          }

          await _start(tester, verse: 2);
          await check();
          for (final route in [
            AppRoutes.quran,
            AppRoutes.quranRead(const VerseRef(112, 1)),
            AppRoutes.listenDownloads,
            AppRoutes.listenReciters,
            AppRoutes.listen,
          ]) {
            await _go(tester, route);
            await check();
          }
          await _go(tester, AppRoutes.listenDownloads);
          final surahs = find.text(
            language == AppLanguage.arabic ? 'السور' : 'Surahs',
          );
          await tester.scrollUntilVisible(
            surahs,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.tap(surahs);
          await tester.pumpAndSettle();
          await check();

          await tester.tap(
            find
                .descendant(
                  of: find.byType(MiniPlayer),
                  matching: find.byType(InkWell),
                )
                .first,
          );
          await tester.pumpAndSettle();
          expect(find.byType(PlayerPanel), findsOneWidget);
          await check();
          final repeat = find.text(
            language == AppLanguage.arabic ? 'ردّد معايا' : 'Memorize with me',
          );
          await tester.ensureVisible(repeat);
          await tester.pumpAndSettle();
          await tester.tap(repeat);
          await tester.pumpAndSettle();
          expect(find.byType(RepeatPanel), findsOneWidget);
          await check();
          handle.dispose();
          expect(player.of('play'), isNotEmpty);
          await _stop(tester);
        });
      }
    }
  }

  testWidgets('switched off by the owner: playback ends and rows go', (
    tester,
  ) async {
    final app = TestApp();
    final player = await _open(tester, app);
    await _start(tester);
    expect(find.byType(MiniPlayer), findsOneWidget);

    await app.db.writeValue(
      remoteAppKey,
      StoredRemote(
        body: appJson(
          switches: {
            'recitations': {
              'on': false,
              'reason': {'ar': 'سبب تجريبي'},
            },
          },
        ),
        answered: app.now,
      ).encode(),
    );
    // As after an answer of the server: the kept one is read again.
    _container(tester).invalidate(remoteAppProvider);
    _container(tester).read(remoteSwitchProvider(RemoteFeature.recitations));
    await tester.pumpAndSettle();

    expect(_container(tester).read(recitationsEnabledProvider), isFalse);
    expect(_now(tester), isNull);
    expect(player.of('stop'), isNotEmpty);
    expect(find.byType(MiniPlayer), findsNothing);
    // The page that was open says why.
    expect(find.textContaining('سبب تجريبي'), findsOneWidget);
    await _start(tester);
    expect(_now(tester), isNull);
    await _go(tester, AppRoutes.quran);
    expect(find.byTooltip('استمع للقرآن'), findsNothing);
  });
}
