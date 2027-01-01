import 'dart:async';
import 'dart:io';

import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/recitation.dart';
import 'package:adhkari/core/recitation_net.dart';
import 'package:adhkari/core/recitation_store.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/listen/downloads.dart';
import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/features/listen/recitation_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

Duration _ms(int ms) => Duration(milliseconds: ms);

void main() {
  group('the times of the verses', () {
    final timings = VerseTimings.parse(sampleTimings, verses: 4)!;

    test('lead from a position to its verse', () {
      expect(timings.count, 4);
      expect(timings.verseAt(_ms(50)), isNull);
      expect(timings.verseAt(_ms(110)), 1);
      expect(timings.verseAt(_ms(2167)), 1);
      expect(timings.verseAt(_ms(2168)), 2);
      expect(timings.verseAt(_ms(90000)), 4);
      expect(timings.startOf(3), _ms(4231));
      expect(timings.endOf(4), _ms(10043));
    });

    test('are refused when the verses are counted another way', () {
      expect(VerseTimings.parse(sampleTimings, verses: 5), isNull);
      expect(VerseTimings.parse('[]', verses: 4), isNull);
      expect(VerseTimings.parse('<html>', verses: 4), isNull);
      expect(
        VerseTimings.parse(
          '[{"ayah":2,"start_time":0,"end_time":5}]',
          verses: 1,
        ),
        isNull,
      );
    });

    test('are refused for a file of another length', () {
      expect(timings.fits(_ms(11000)), isTrue);
      expect(timings.fits(_ms(5000)), isFalse);
      // As one reading serves: 35 seconds of times for 110 seconds of sound.
      final other = VerseTimings.parse(
        File('test/fixtures/mp3quran/timing_read113_surah112.json')
            .readAsStringSync(),
        verses: 4,
      )!;
      expect(other.fits(_ms(110200)), isFalse);
    });
  });

  test('repeating goes verse by verse, then the whole range again', () {
    List<String> run(RepeatPlan plan) {
      final steps = <String>[];
      for (RepeatStep? s = plan.first; s != null; s = plan.after(s)) {
        steps.add('$s');
      }
      return steps;
    }

    expect(
      run(
        const RepeatPlan(
          from: 2,
          to: 3,
          verseTimes: 2,
          rangeTimes: 2,
          pause: false,
        ),
      ),
      [
        '2 x1/1', '2 x2/1', '3 x1/1', '3 x2/1', //
        '2 x1/2', '2 x2/2', '3 x1/2', '3 x2/2',
      ],
    );
    // A silence to repeat in only when it is asked for.
    expect(run(const RepeatPlan(from: 1, to: 1, verseTimes: 2)), [
      '1 x1/1',
      '1 x2/1',
    ]);
    expect(run(const RepeatPlan(from: 1, to: 1, verseTimes: 2, pause: true)), [
      '1 x1/1',
      '1 x1/1 silent',
      '1 x2/1',
      '1 x2/1 silent',
    ]);
  });

  test('the length is what the player says, else the last verse', () {
    final times = VerseTimings.parse(sampleTimings, verses: 4)!;
    const said = Duration(seconds: 12);
    expect(recitationLength(said, times), said);
    expect(recitationLength(null, times), times.endOf(4));
    expect(recitationLength(Duration.zero, times), times.endOf(4));
    expect(recitationLength(null, null), isNull);
    expect(recitationLength(Duration.zero, null), isNull);
  });

  test('a drag of the bar stays inside the file and the repeated verses', () {
    final times = VerseTimings.parse(sampleTimings, verses: 4)!;
    final length = times.endOf(4);
    expect(seekTarget(_ms(-5), length: length).at, Duration.zero);
    expect(seekTarget(_ms(99000), length: length).at, length);
    expect(seekTarget(_ms(99000)).at, _ms(99000));
    final free = seekTarget(times.startOf(3), timings: times);
    expect((free.at, free.verse), (times.startOf(3), 3));
    const plan = RepeatPlan(from: 2, to: 3);
    final early = seekTarget(Duration.zero, timings: times, plan: plan);
    expect((early.at, early.verse), (times.startOf(2), 2));
    final late = seekTarget(length, timings: times, plan: plan);
    expect((late.at, late.verse), (times.startOf(3), 3));
  });

  test('only https to the two hosts is asked', () {
    bool allowed(String url) => isRecitationUrl(Uri.parse(url));
    expect(allowed('https://cdn.mp3quran.net/audio/x/001.mp3'), isTrue);
    expect(allowed('https://www.mp3quran.net/api/v3/ayat_timing'), isTrue);
    expect(allowed('http://cdn.mp3quran.net/x'), isFalse);
    expect(allowed('https://mp3quran.net.example.com/x'), isFalse);
    expect(allowed('https://server8.mp3quran.net/x'), isFalse);
    expect(allowed('https://a@cdn.mp3quran.net/x'), isFalse);
    expect(allowed('https://cdn.mp3quran.net:8443/x'), isFalse);
  });

  test('the transport refuses any other address before connecting', () {
    expect(
      HttpRecitationTransport().resolve(Uri.parse('https://example.com/a')),
      throwsA(isA<RecitationException>()),
    );
  });

  group('the list of readings', () {
    final catalog = testReadings;

    test('has each well-known reading, timed and complete', () {
      expect(catalog.readings.length, greaterThan(200));
      expect(catalog.curated.map((r) => r.id), curatedReadings);
      for (final reading in catalog.curated) {
        expect(reading.timed, isTrue, reason: reading.english);
        expect(reading.all.length, surahCount, reason: reading.english);
      }
      // al-Husary, whatever stands first in the list.
      expect(catalog.fallback.id, defaultReading);
    });

    test('offers each reading once: starred, well-known, then the rest', () {
      // Yasser Al-Dosari and Ahmad Al-Ajmy are among the well-known.
      expect(catalog.byId(92)!.english, contains('Dosari'));
      expect(catalog.byId(5)!.english, contains('Ajmy'));
      expect(curatedReadings, containsAll([92, 5]));
      final other = catalog.readings
          .firstWhere((r) => !curatedReadings.contains(r.id))
          .id;
      final (:starred, :known, :others) = catalog.ordered('', 'ar', {
        92,
        other,
      });
      expect(starred.map((r) => r.id), [92, other]);
      expect(known.map((r) => r.id), [
        for (final id in curatedReadings)
          if (id != 92) id,
      ]);
      final all = [...starred, ...known, ...others];
      expect(all.toSet(), hasLength(catalog.readings.length));
      expect(all, hasLength(catalog.readings.length));
      expect(catalog.ordered('no such reciter', 'en', {92}).starred, isEmpty);
    });

    test('is searched by name in both languages', () {
      final husary = catalog.byId(118)!;
      expect(catalog.search(husary.arabic, 'ar'), contains(husary));
      expect(catalog.search('hussary', 'en'), contains(husary));
      expect(catalog.search('no such reciter', 'en'), isEmpty);
      expect(catalog.search('', 'ar').length, catalog.readings.length);
    });

    test('knows the surahs of a partial reading', () {
      final part = catalog.readings.firstWhere((r) => r.surahs != null);
      final first = part.surahs!.first;
      expect(part.has(first), isTrue);
      expect(part.before(first), isNull);
      expect(part.after(part.surahs!.last), isNull);
      expect(catalog.fallback.audioUrl(2).toString(), endsWith('/002.mp3'));
    });

    test('leaves out an address outside the hosts', () {
      final parsed = ReadingCatalog.parse(
        '{"readings":[{"id":1,"reciter":1,"ar":"a","en":"a",'
        '"styleAr":"m","styleEn":"m","server":"https://example.com/a/"}]}',
      );
      expect(parsed.readings, isEmpty);
    });
  });

  test('a half-finished file is never taken for a surah', () {
    final folder = Directory.systemTemp.createTempSync('recitations');
    addTearDown(() => folder.deleteSync(recursive: true));
    final store = RecitationStore(folder);
    store.part(5, 2)!
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    expect(store.has(5, 2), isFalse);
    expect(store.stored().single.partial, [2]);
    expect(store.stored().single.surahs, isEmpty);
    store.finish(5, 2);
    expect(store.has(5, 2), isTrue);
    expect(store.stored().single.surahs, [2]);
    expect(store.stored().single.bytes, 3);
    store.delete(5, 2);
    expect(store.stored(), isEmpty);

    expect(
      surahDownload(file: false, part: true, queued: false, current: false),
      SurahDownload.partial,
    );
    expect(
      surahDownload(file: false, part: true, queued: true, current: true),
      SurahDownload.downloading,
    );
    expect(
      surahDownload(file: true, part: false, queued: true, current: false),
      SurahDownload.done,
    );
  });

  test(
    'a download stops without a connection and goes on when asked',
    () async {
      // Files are written for real, which takes as long as it takes.
      Future<void> until(bool Function() done) async {
        for (var i = 0; i < 500 && !done(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      }

      final folder = Directory.systemTemp.createTempSync('recitations');
      addTearDown(() => folder.deleteSync(recursive: true));
      final transport = FakeRecitations()..timings = sampleTimings;
      final container = ProviderContainer(
        overrides: [
          // The switch of the control panel is kept in the database.
          recitationsEnabledProvider.overrideWithValue(true),
          recitationTransportProvider.overrideWithValue(transport),
          recitationStoreProvider.overrideWith(
            (ref) => RecitationStore(folder),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.listen(downloadsProvider, (_, _) {});
      final downloads = container.read(downloadsProvider.notifier);
      final reading = testReadings.fallback;

      expect(await downloads.sizeOf(reading, [112, 113]), 2000);
      transport.offline = true;
      await downloads.add(reading, [112, 113]);
      await until(() => container.read(downloadsProvider).problem != null);
      var state = container.read(downloadsProvider);
      expect(state.problem, RecitationProblem.offline);
      expect(state.queue.length, 2);

      transport.offline = false;
      await downloads.retry();
      await until(() => container.read(downloadsProvider).queue.isEmpty);
      state = container.read(downloadsProvider);
      expect(state.queue, isEmpty);
      final store = await container.read(recitationStoreProvider.future);
      expect(store.stored().single.surahs, [112, 113]);
      expect(store.times(reading.id, 112), sampleTimings);

      await downloads.delete(reading.id);
      expect(store.stored(), isEmpty);
    },
  );

  test('what a cancelled download left is not listed any more', () async {
    final folder = Directory.systemTemp.createTempSync('recitations');
    addTearDown(() => folder.deleteSync(recursive: true));
    final transport = _Stuck()..timings = sampleTimings;
    final container = ProviderContainer(
      overrides: [
        recitationTransportProvider.overrideWithValue(transport),
        // The switch of the control panel is read from the database.
        recitationsEnabledProvider.overrideWithValue(true),
        recitationStoreProvider.overrideWith((ref) => RecitationStore(folder)),
      ],
    );
    addTearDown(container.dispose);
    container.listen(downloadsProvider, (_, _) {});
    container.listen(storedReadingsProvider, (_, _) {});
    final downloads = container.read(downloadsProvider.notifier);
    await downloads.add(testReadings.fallback, [112]);
    await transport.started.future;
    await downloads.cancel(testReadings.fallback.id);
    expect(await container.read(storedReadingsProvider.future), isNotEmpty);
    transport.stop.complete();
    await pumpEventQueue();
    expect(await container.read(storedReadingsProvider.future), isEmpty);
  });

  test('the choices survive a damaged value', () {
    expect(RecitationPrefs.decode('{').reading, isNull);
    expect(RecitationPrefs.decode('{"speed":7}').speed, 1);
    final prefs = RecitationPrefs.decode(
      const RecitationPrefs(
        reading: 53,
        favorites: {1, 2},
        speed: 1.25,
        continueNext: false,
      ).encode(),
    );
    expect(prefs.reading, 53);
    expect(prefs.favorites, {1, 2});
    expect(prefs.speed, 1.25);
    expect(prefs.continueNext, isFalse);
  });

  test('no adhan, no moment to stop for', () {
    expect(nextAdhan(DateTime(2026, 3, 10), const AppSettings()), isNull);
  });
}

/// Half a surah arrives, and the rest waits until the test says.
class _Stuck extends FakeRecitations {
  final started = Completer<void>();
  final stop = Completer<void>();

  @override
  Future<void> download(
    Uri url,
    File part, {
    required void Function(int received, int total) onBytes,
    required bool Function() cancelled,
  }) async {
    part.parent.createSync(recursive: true);
    part.writeAsBytesSync([1]);
    started.complete();
    await stop.future;
  }
}
