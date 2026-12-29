import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/my_wird.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

/// The schema as version 1 of the app created it, which must not be edited.
const _version1 = [
  'CREATE TABLE "sessions" ("day" TEXT NOT NULL, "kind" TEXT NOT NULL, '
      '"current_id" TEXT NULL, "minutes" INTEGER NULL, "selected_ids" TEXT '
      'NULL, "completed_at" INTEGER NULL, PRIMARY KEY ("day", "kind"))',
  'CREATE TABLE "counts" ("day" TEXT NOT NULL, "kind" TEXT NOT NULL, '
      '"dhikr_id" TEXT NOT NULL, "count" INTEGER NOT NULL, "skipped" INTEGER '
      'NOT NULL DEFAULT 0 CHECK ("skipped" IN (0, 1)), PRIMARY KEY ("day", '
      '"kind", "dhikr_id"))',
  'CREATE TABLE "favorites" ("dhikr_id" TEXT NOT NULL, "added_at" INTEGER '
      'NOT NULL, PRIMARY KEY ("dhikr_id"))',
  'CREATE TABLE "memo_cards" ("dhikr_id" TEXT NOT NULL, "step" INTEGER NOT '
      'NULL DEFAULT 0, "due_day" TEXT NOT NULL, PRIMARY KEY ("dhikr_id"))',
  'CREATE TABLE "tasbih_entries" ("id" INTEGER NOT NULL PRIMARY KEY '
      'AUTOINCREMENT, "finished_at" INTEGER NOT NULL, "count" INTEGER NOT '
      'NULL, "target" INTEGER NULL)',
  'CREATE TABLE "key_values" ("key" TEXT NOT NULL, "value" TEXT NOT NULL, '
      'PRIMARY KEY ("key"))',
];

void main() {
  Future<List<String>> ids(AppDatabase db) async => [
    for (final i in await db.myWird()) i.dhikrId,
  ];

  test(
    'a database of version 1 gets the new tables and keeps its data',
    () async {
      final db = AppDatabase(
        NativeDatabase.memory(
          setup: (raw) {
            _version1.forEach(raw.execute);
            raw
              ..execute(
                'INSERT INTO sessions (day, kind, current_id, completed_at) '
                "VALUES ('2026-03-09', 'morning', 'a', 1773000000)",
              )
              ..execute(
                'INSERT INTO counts (day, kind, dhikr_id, count) '
                "VALUES ('2026-03-09', 'morning', 'a', 3)",
              )
              ..execute("INSERT INTO favorites VALUES ('b', 1773000000)")
              ..execute("INSERT INTO memo_cards VALUES ('c', 2, '2026-03-17')")
              ..execute(
                'INSERT INTO tasbih_entries (finished_at, count) '
                'VALUES (1773000000, 40)',
              )
              ..execute("INSERT INTO key_values VALUES ('settings', '{}')")
              ..execute('PRAGMA user_version = 1');
          },
        ),
      );
      expect(
        (await db.session('2026-03-09', WirdKind.morning))!.currentId,
        'a',
      );
      expect(
        (await db.countsOf('2026-03-09', WirdKind.morning)).single.count,
        3,
      );
      expect(await db.watchFavorites().first, {'b'});
      expect((await db.watchMemoCards().first).single.step, 2);
      expect((await db.watchTasbihLog().first).single.count, 40);
      expect(await db.readValue('settings'), '{}');

      await db.addToMyWird([('a', 3)]);
      await db.saveMyWirdStep(
        day: '2026-03-10',
        dhikrId: 'a',
        count: 1,
        skipped: false,
        currentId: 'a',
      );
      expect(await ids(db), ['a']);
      expect((await db.myWirdCountsOn('2026-03-10')).single.count, 1);
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), db.schemaVersion);
      await db.close();
    },
  );

  test('adding, ordering, removing and restoring keep the order', () async {
    final db = memoryDatabase();
    await db.addToMyWird([('a', 1), ('b', 3), ('c', 7)]);
    // Adding what is there changes neither its place nor its number.
    await db.addToMyWird([('b', 99), ('d', 1), ('d', 2)]);
    expect(await ids(db), ['a', 'b', 'c', 'd']);
    expect([for (final i in await db.myWird()) i.times], [1, 3, 7, 1]);

    final b = (await db.myWird())[1];
    await db.removeFromMyWird('b');
    expect(await ids(db), ['a', 'c', 'd']);
    await db.restoreMyWirdItem(b);
    expect(await ids(db), ['a', 'b', 'c', 'd']);
    expect((await db.myWird())[1].times, 3);

    // 'b' is not named, as when the content no longer has it.
    await db.orderMyWird(['d', 'a', 'c', 'unknown']);
    expect(await ids(db), ['d', 'b', 'a', 'c']);

    await db.setMyWirdTimes('a', 100);
    expect((await db.myWird())[2].times, 100);
    await db.close();
  });

  test('records that are gone or not counted are left out', () async {
    final db = memoryDatabase();
    final dhikr = devContent.of(WirdKind.morning).first;
    final hadith = devContent.inChapter(Chapter.hadiths).first;
    await db.addToMyWird([('gone', 2), (hadith.id, 1), (dhikr.id, 2)]);
    final wird = resolveMyWird(devContent, await db.myWird());
    expect([for (final e in wird) e.dhikr.id], [dhikr.id]);
    expect(wird.single.times, 2);
    await db.close();
  });

  test('the wird of the user stays out of the calendar', () async {
    final db = memoryDatabase();
    await db.addToMyWird([('a', 1)]);
    await db.saveMyWirdStep(
      day: '2026-03-10',
      dhikrId: 'a',
      count: 1,
      skipped: false,
      currentId: 'a',
    );
    await db.completeMyWird('2026-03-10', DateTime(2026, 3, 10, 9));
    expect((await db.myWirdDay('2026-03-10'))!.completedAt, isNotNull);
    expect(await db.watchReadingDays().first, isEmpty);
    expect(await db.completedOn('2026-03-10'), isEmpty);
    // Starting over keeps the day marked.
    await db.restartMyWird('2026-03-10');
    expect(await db.myWirdCountsOn('2026-03-10'), isEmpty);
    expect((await db.myWirdDay('2026-03-10'))!.completedAt, isNotNull);
    await db.close();
  });
}
