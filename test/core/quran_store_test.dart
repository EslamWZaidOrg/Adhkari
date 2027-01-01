import 'dart:io';

import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

const _tables = [
  'quran_bookmarks',
  'quran_reading_days',
  'khatmas',
  'quran_memo_cards',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('upgrades version 2, keeping what is there', () async {
    final dir = Directory.systemTemp.createTempSync('adhkari_v2');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/db.sqlite');

    // Version 2 was this file without the tables of the Quran.
    var db = AppDatabase(NativeDatabase(file));
    await db.writeValue('kept', 'yes');
    for (final table in _tables) {
      await db.customStatement('DROP TABLE $table');
    }
    await db.customStatement('PRAGMA user_version = 2');
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    addTearDown(() => db.close());
    expect(await db.readValue('kept'), 'yes');
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.data.values.single, 3);
    await db.setQuranBookmark(2, 255, color: 1, now: DateTime(2026, 1, 2));
    expect((await db.watchQuranBookmarks().first).single.ayah, 255);
    expect(await db.watchKhatmas().first, isEmpty);
    expect(await db.watchQuranReadingDays().first, isEmpty);
    expect(await db.watchQuranMemoCards().first, isEmpty);
  });

  test('keeps bookmarks, reading days, khatmas and passages', () async {
    final db = memoryDatabase();
    addTearDown(db.close);
    final now = DateTime(2026, 3, 10);

    await db.setQuranBookmark(3, 5, color: 0, now: now);
    await db.setQuranBookmark(2, 9, color: 0, now: now, note: 'n');
    await db.setQuranBookmark(2, 9, color: 2, now: now);
    var marks = await db.watchQuranBookmarks().first;
    expect(
      [for (final m in marks) (m.surah, m.ayah, m.color)],
      [(2, 9, 2), (3, 5, 0)],
    );
    await db.removeQuranBookmark(2, 9);
    marks = await db.watchQuranBookmarks().first;
    expect(marks, hasLength(1));

    await db.addQuranReading('2026-03-10', 7, 16);
    await db.addQuranReading('2026-03-10', 17, 21);
    final day = (await db.watchQuranReadingDays().first).single;
    expect((day.verses, day.fromIndex, day.toIndex), (15, 7, 21));

    final id = await db.addKhatma(
      KhatmasCompanion.insert(
        name: 'Khatma',
        startDay: '2026-03-10',
        endDay: const Value('2026-04-08'),
        fromIndex: 0,
        toIndex: 6235,
      ),
    );
    var khatma = (await db.watchKhatmas().first).single;
    expect((khatma.id, khatma.shared, khatma.reachedIndex), (id, false, null));
    await db.updateKhatma(khatma.copyWith(reachedIndex: const Value(100)));
    khatma = (await db.watchKhatmas().first).single;
    expect(khatma.reachedIndex, 100);
    await db.removeKhatma(id);
    expect(await db.watchKhatmas().first, isEmpty);

    await db.saveQuranMemoCard(112, 1, 4, step: 0, dueDay: '2026-03-11');
    await db.saveQuranMemoCard(112, 1, 4, step: 1, dueDay: '2026-03-14');
    expect((await db.watchQuranMemoCards().first).single.step, 1);
    await db.removeQuranMemoCard(112, 1, 4);
    expect(await db.watchQuranMemoCards().first, isEmpty);
  });

  test('remembers the last place, and shrugs off a damaged one', () async {
    final db = memoryDatabase();
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    container.listen(quranPlaceProvider, (_, _) {});
    expect(await container.read(quranPlaceProvider.future), isNull);

    await saveQuranPlace(
      db,
      const QuranPlace(VerseRef(18, 10), 'name', latinName: 'latin'),
    );
    await pumpEventQueue();
    final place = container.read(quranPlaceProvider).value!;
    expect(
      (place.ref, place.surahName, place.latinName),
      (const VerseRef(18, 10), 'name', 'latin'),
    );
    for (final bad in [null, '', '{', '[]', '{"surah":"2"}']) {
      expect(QuranPlace.decode(bad), isNull, reason: '$bad');
    }
  });

  test('has its own text size and layout', () {
    final settings = const AppSettings().copyWith(
      quranFontSize: 34,
      quranLayout: QuranLayout.flow,
    );
    final read = AppSettings.fromJson(settings.toJson());
    expect(
      (read.quranFontSize, read.quranLayout, read.fontSize),
      (34, QuranLayout.flow, 26),
    );
    expect(AppSettings.fromJson({'quranFontSize': 900}).quranFontSize, 44);
    for (final json in [
      <String, Object?>{},
      {'quranLayout': 'book'},
    ]) {
      expect(AppSettings.fromJson(json).quranLayout, QuranLayout.pages);
    }
    expect(
      const AppSettings(seniorMode: true).quranReadingFontSize,
      AppSettings.seniorFontSize,
    );
  });

  test('loads the bundled asset away from the screen', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final watch = Stopwatch()..start();
    container.listen(quranSearchProvider, (_, _) {});
    final search = await container.read(quranSearchProvider.future);
    // ignore: avoid_print
    print('Quran: ready to search in ${watch.elapsedMilliseconds} ms');
    expect(search.quran.length, 6236);
    // What the build folded is what the app would fold now.
    for (final query in ['الصلاة', 'السماوات', 'الليل']) {
      expect(search.find(query).verses, testQuranSearch.find(query).verses);
    }
    expect(search.quran.meta, isNotNull);
  });
}
