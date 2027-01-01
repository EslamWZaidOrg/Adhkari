import 'dart:convert';

import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/khatma.dart';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'database.g.dart';

/// One reading of a wird on one day.
class Sessions extends Table {
  TextColumn get day => text()();
  TextColumn get kind => text()();
  TextColumn get currentId => text().nullable()();

  /// Chosen time limit in minutes. Null means the full wird.
  IntColumn get minutes => integer().nullable()();

  /// Ids picked for the time limit, as a JSON list.
  TextColumn get selectedIds => text().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {day, kind};
}

class Counts extends Table {
  TextColumn get day => text()();
  TextColumn get kind => text()();
  TextColumn get dhikrId => text()();
  IntColumn get count => integer()();
  BoolColumn get skipped => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {day, kind, dhikrId};
}

class Favorites extends Table {
  TextColumn get dhikrId => text()();
  DateTimeColumn get addedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {dhikrId};
}

class MemoCards extends Table {
  TextColumn get dhikrId => text()();

  /// Number of successful reviews in a row.
  IntColumn get step => integer().withDefault(const Constant(0))();
  TextColumn get dueDay => text()();

  @override
  Set<Column> get primaryKey => {dhikrId};
}

class TasbihEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get finishedAt => dateTime()();
  IntColumn get count => integer()();
  IntColumn get target => integer().nullable()();
}

class KeyValues extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// The adhkar of a wird that the user built, in the user's order. There is one
/// for now, [AppDatabase.myWirdId]; the column leaves room for more.
class MyWirdItems extends Table {
  IntColumn get wird => integer()();
  TextColumn get dhikrId => text()();
  IntColumn get position => integer()();

  /// How many times the user wants to say it.
  IntColumn get times => integer()();

  @override
  Set<Column> get primaryKey => {wird, dhikrId};
}

/// One day of a wird of the user: the place reached and when it was finished.
/// Kept apart from [Sessions], so that it is not counted in the calendar.
class MyWirdDays extends Table {
  IntColumn get wird => integer()();
  TextColumn get day => text()();
  TextColumn get currentId => text().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {wird, day};
}

class MyWirdCounts extends Table {
  IntColumn get wird => integer()();
  TextColumn get day => text()();
  TextColumn get dhikrId => text()();
  IntColumn get count => integer()();
  BoolColumn get skipped => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {wird, day, dhikrId};
}

// The Quran. Verses are counted from 0 over the whole text
// (QuranText.indexOf), and ranges include both ends.

class QuranBookmarks extends Table {
  IntColumn get surah => integer()();
  IntColumn get ayah => integer()();

  /// The index of the color in BookmarkColor.
  IntColumn get color => integer()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get note => text().nullable()();

  @override
  Set<Column> get primaryKey => {surah, ayah};
}

/// What was read of the Quran on a day.
class QuranReadingDays extends Table {
  TextColumn get day => text()();
  IntColumn get verses => integer()();

  /// The first verse of the first reading and the last one of the latest.
  IntColumn get fromIndex => integer()();
  IntColumn get toIndex => integer()();

  @override
  Set<Column> get primaryKey => {day};
}

/// A reading of a range of the Quran over days.
class Khatmas extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get startDay => text()();

  /// A plan ends on a day or takes some minutes a day: one of the two is set.
  TextColumn get endDay => text().nullable()();
  IntColumn get minutesPerDay => integer().nullable()();
  IntColumn get fromIndex => integer()();
  IntColumn get toIndex => integer()();

  /// The last verse read. Null before the first.
  IntColumn get reachedIndex => integer().nullable()();
  DateTimeColumn get finishedAt => dateTime().nullable()();

  /// A family khatma: the user reads [part] of [parts], from 1, of the khatma
  /// known by [shareId] on every phone that takes part.
  BoolColumn get shared => boolean().withDefault(const Constant(false))();
  TextColumn get shareId => text().nullable()();
  IntColumn get part => integer().nullable()();
  IntColumn get parts => integer().nullable()();

  /// The day the plan was paused, while it is.
  TextColumn get pausedDay => text().nullable()();

  /// The last day on which it moved, and the first verse that was not read
  /// when that day began.
  TextColumn get progressDay => text().nullable()();
  IntColumn get dayStart => integer().nullable()();
}

/// A passage that is being memorized, reviewed like [MemoCards].
class QuranMemoCards extends Table {
  IntColumn get surah => integer()();
  IntColumn get fromAyah => integer()();
  IntColumn get toAyah => integer()();

  /// Number of successful reviews in a row.
  IntColumn get step => integer().withDefault(const Constant(0))();
  TextColumn get dueDay => text()();

  @override
  Set<Column> get primaryKey => {surah, fromAyah, toAyah};
}

@DriftDatabase(
  tables: [
    Sessions,
    Counts,
    Favorites,
    MemoCards,
    TasbihEntries,
    KeyValues,
    MyWirdItems,
    MyWirdDays,
    MyWirdCounts,
    QuranBookmarks,
    QuranReadingDays,
    Khatmas,
    QuranMemoCards,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'adhkari'));

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(myWirdItems);
        await m.createTable(myWirdDays);
        await m.createTable(myWirdCounts);
      }
      if (from < 3) {
        await m.createTable(quranBookmarks);
        await m.createTable(quranReadingDays);
        await m.createTable(khatmas);
        await m.createTable(quranMemoCards);
      }
    },
    beforeOpen: (details) async {
      // The reminder receiver may open the file while the app is running.
      await customStatement('PRAGMA busy_timeout = 5000');
    },
  );

  // Key-value storage.

  Future<String?> readValue(String key) async => (await (select(
    keyValues,
  )..where((t) => t.key.equals(key))).getSingleOrNull())?.value;

  Future<void> writeValue(String key, String value) => into(
    keyValues,
  ).insertOnConflictUpdate(KeyValuesCompanion.insert(key: key, value: value));

  Stream<String?> watchValue(String key) =>
      (select(keyValues)..where((t) => t.key.equals(key)))
          .watchSingleOrNull()
          .map((row) => row?.value);

  // The Quran.

  /// In the order of the mushaf.
  Stream<List<QuranBookmark>> watchQuranBookmarks() =>
      (select(quranBookmarks)..orderBy([
            (t) => OrderingTerm(expression: t.surah),
            (t) => OrderingTerm(expression: t.ayah),
          ]))
          .watch();

  /// Adds a bookmark, or changes the color and note of the one of that verse.
  Future<void> setQuranBookmark(
    int surah,
    int ayah, {
    required int color,
    required DateTime now,
    String? note,
  }) => into(quranBookmarks).insertOnConflictUpdate(
    QuranBookmarksCompanion.insert(
      surah: surah,
      ayah: ayah,
      color: color,
      createdAt: now,
      note: Value(note),
    ),
  );

  Future<void> removeQuranBookmark(int surah, int ayah) => (delete(
    quranBookmarks,
  )..where((t) => t.surah.equals(surah) & t.ayah.equals(ayah))).go();

  Stream<List<QuranReadingDay>> watchQuranReadingDays() => (select(
    quranReadingDays,
  )..orderBy([(t) => OrderingTerm(expression: t.day)])).watch();

  /// Adds the verses [fromIndex] to [toIndex] to what was read on [day], and
  /// moves the khatmas that were at their place.
  Future<void> addQuranReading(String day, int fromIndex, int toIndex) =>
      transaction(() async {
        final read = await (select(
          quranReadingDays,
        )..where((t) => t.day.equals(day))).getSingleOrNull();
        await into(quranReadingDays).insertOnConflictUpdate(
          QuranReadingDaysCompanion.insert(
            day: day,
            verses: (read?.verses ?? 0) + toIndex - fromIndex + 1,
            fromIndex: read?.fromIndex ?? fromIndex,
            toIndex: toIndex,
          ),
        );
        for (final khatma in await select(khatmas).get()) {
          final moved = khatmaAfterReading(khatma, fromIndex, toIndex, day);
          if (moved != null) await updateKhatma(moved);
        }
      });

  /// The newest first.
  Stream<List<Khatma>> watchKhatmas() =>
      (select(khatmas)..orderBy([
            (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
          ]))
          .watch();

  Future<List<Khatma>> allKhatmas() => select(khatmas).get();

  /// Returns the id of the new khatma.
  Future<int> addKhatma(KhatmasCompanion khatma) =>
      into(khatmas).insert(khatma);

  Future<void> updateKhatma(Khatma khatma) => update(khatmas).replace(khatma);

  Future<void> removeKhatma(int id) =>
      (delete(khatmas)..where((t) => t.id.equals(id))).go();

  Stream<List<QuranMemoCard>> watchQuranMemoCards() => (select(
    quranMemoCards,
  )..orderBy([(t) => OrderingTerm(expression: t.dueDay)])).watch();

  Future<void> saveQuranMemoCard(
    int surah,
    int fromAyah,
    int toAyah, {
    required int step,
    required String dueDay,
  }) => into(quranMemoCards).insertOnConflictUpdate(
    QuranMemoCardsCompanion.insert(
      surah: surah,
      fromAyah: fromAyah,
      toAyah: toAyah,
      step: Value(step),
      dueDay: dueDay,
    ),
  );

  Future<void> removeQuranMemoCard(int surah, int fromAyah, int toAyah) =>
      (delete(quranMemoCards)..where(
            (t) =>
                t.surah.equals(surah) &
                t.fromAyah.equals(fromAyah) &
                t.toAyah.equals(toAyah),
          ))
          .go();

  // Reading sessions.

  Future<Session?> session(String day, WirdKind kind) =>
      (select(sessions)
            ..where((t) => t.day.equals(day) & t.kind.equals(kind.category)))
          .getSingleOrNull();

  Future<List<Count>> countsOf(String day, WirdKind kind) => (select(
    counts,
  )..where((t) => t.day.equals(day) & t.kind.equals(kind.category))).get();

  /// Stores one step of a reading in a single transaction, so that closing the
  /// app never leaves the count and the position out of step.
  Future<void> saveStep({
    required String day,
    required WirdKind kind,
    required String dhikrId,
    required int count,
    required bool skipped,
    required String currentId,
  }) => transaction(() async {
    await into(counts).insertOnConflictUpdate(
      CountsCompanion.insert(
        day: day,
        kind: kind.category,
        dhikrId: dhikrId,
        count: count,
        skipped: Value(skipped),
      ),
    );
    await savePosition(day, kind, currentId);
  });

  Future<void> savePosition(String day, WirdKind kind, String currentId) =>
      into(sessions).insert(
        SessionsCompanion.insert(
          day: day,
          kind: kind.category,
          currentId: Value(currentId),
        ),
        onConflict: DoUpdate(
          (_) => SessionsCompanion(currentId: Value(currentId)),
        ),
      );

  Future<void> saveSelection(
    String day,
    WirdKind kind, {
    required int? minutes,
    required List<String>? ids,
  }) {
    final selected = Value(ids == null ? null : jsonEncode(ids));
    return into(sessions).insert(
      SessionsCompanion.insert(
        day: day,
        kind: kind.category,
        minutes: Value(minutes),
        selectedIds: selected,
      ),
      onConflict: DoUpdate(
        (_) =>
            SessionsCompanion(minutes: Value(minutes), selectedIds: selected),
      ),
    );
  }

  Future<void> markCompleted(String day, WirdKind kind, DateTime at) =>
      (update(sessions)..where(
            (t) =>
                t.day.equals(day) &
                t.kind.equals(kind.category) &
                t.completedAt.isNull(),
          ))
          .write(SessionsCompanion(completedAt: Value(at)));

  /// Starts the wird over. The day stays marked as completed.
  Future<void> restart(String day, WirdKind kind) => transaction(() async {
    await (delete(
      counts,
    )..where((t) => t.day.equals(day) & t.kind.equals(kind.category))).go();
    await (update(
      sessions,
    )..where((t) => t.day.equals(day) & t.kind.equals(kind.category))).write(
      const SessionsCompanion(
        currentId: Value(null),
        minutes: Value(null),
        selectedIds: Value(null),
      ),
    );
  });

  Future<List<Session>> sessionsOn(String day) =>
      (select(sessions)..where((t) => t.day.equals(day))).get();

  Stream<List<Session>> watchSessionsOn(String day) =>
      (select(sessions)..where((t) => t.day.equals(day))).watch();

  Stream<List<Count>> watchCountsOn(String day) =>
      (select(counts)..where((t) => t.day.equals(day))).watch();

  Future<Set<WirdKind>> completedOn(String day) async => {
    for (final s in await (select(
      sessions,
    )..where((t) => t.day.equals(day) & t.completedAt.isNotNull())).get())
      ?WirdKind.fromCategory(s.kind),
  };

  /// Days on which something was read.
  Stream<Set<String>> watchReadingDays() {
    final query = selectOnly(counts, distinct: true)
      ..addColumns([counts.day])
      ..where(counts.count.isBiggerThanValue(0));
    return query.watch().map(
      (rows) => {for (final row in rows) row.read(counts.day)!},
    );
  }

  // Favorites.

  Stream<Set<String>> watchFavorites() =>
      select(favorites)
          .watch()
          .map((rows) => {for (final row in rows) row.dhikrId});

  Future<void> setFavorite(String id, DateTime now, {required bool on}) => on
      ? into(favorites).insertOnConflictUpdate(
          FavoritesCompanion.insert(dhikrId: id, addedAt: now),
        )
      : (delete(favorites)..where((t) => t.dhikrId.equals(id))).go();

  // Memorization.

  Stream<List<MemoCard>> watchMemoCards() => (select(
    memoCards,
  )..orderBy([(t) => OrderingTerm(expression: t.dueDay)])).watch();

  Future<void> saveMemoCard(String id, int step, String dueDay) =>
      into(memoCards).insertOnConflictUpdate(
        MemoCardsCompanion.insert(
          dhikrId: id,
          step: Value(step),
          dueDay: dueDay,
        ),
      );

  Future<void> removeMemoCard(String id) =>
      (delete(memoCards)..where((t) => t.dhikrId.equals(id))).go();

  // Tasbih.

  /// The whole log, newest first, so that the totals of a day are complete.
  Stream<List<TasbihEntry>> watchTasbihLog() =>
      (select(tasbihEntries)..orderBy([
            (t) => OrderingTerm(expression: t.id, mode: OrderingMode.desc),
          ]))
          .watch();

  /// The id of the new entry, for a reset that is taken back.
  Future<int> addTasbih(DateTime at, int count, int? target) =>
      into(tasbihEntries).insert(
        TasbihEntriesCompanion.insert(
          finishedAt: at,
          count: count,
          target: Value(target),
        ),
      );

  Future<void> removeTasbih(int id) =>
      (delete(tasbihEntries)..where((t) => t.id.equals(id))).go();

  Future<void> clearTasbihLog() => delete(tasbihEntries).go();

  // The wird of the user.

  static const myWirdId = 1;

  SimpleSelectStatement<$MyWirdItemsTable, MyWirdItem> _myWird() =>
      select(myWirdItems)
        ..where((t) => t.wird.equals(myWirdId))
        ..orderBy([
          (t) => OrderingTerm(expression: t.position),
          (t) => OrderingTerm(expression: t.dhikrId),
        ]);

  Future<List<MyWirdItem>> myWird() => _myWird().get();

  Stream<List<MyWirdItem>> watchMyWird() => _myWird().watch();

  /// Adds the adhkar that are not in the wird yet at its end, in the given
  /// order, each with its number of times.
  Future<void> addToMyWird(Iterable<(String, int)> adhkar) =>
      transaction(() async {
        final items = await myWird();
        final ids = {for (final i in items) i.dhikrId};
        var position = items.isEmpty ? 0 : items.last.position + 1;
        for (final (id, times) in adhkar) {
          if (!ids.add(id)) continue;
          await into(myWirdItems).insert(
            MyWirdItemsCompanion.insert(
              wird: myWirdId,
              dhikrId: id,
              position: position++,
              times: times,
            ),
          );
        }
      });

  Future<void> removeFromMyWird(String id) => (delete(
    myWirdItems,
  )..where((t) => t.wird.equals(myWirdId) & t.dhikrId.equals(id))).go();

  /// Puts a removed item back where it was, with its number of times.
  Future<void> restoreMyWirdItem(MyWirdItem item) => transaction(() async {
    final items = [
      for (final i in await myWird())
        if (i.dhikrId != item.dhikrId) i,
    ];
    var at = items.indexWhere((i) => i.position >= item.position);
    if (at < 0) at = items.length;
    await _writeMyWird(items..insert(at, item));
  });

  Future<void> setMyWirdTimes(String id, int times) =>
      (update(myWirdItems)
            ..where((t) => t.wird.equals(myWirdId) & t.dhikrId.equals(id)))
          .write(MyWirdItemsCompanion(times: Value(times)));

  /// Puts the adhkar of [ids] in that order. Items that are not named, such as
  /// those the content no longer has, keep their places.
  Future<void> orderMyWird(List<String> ids) => transaction(() async {
    final items = await myWird();
    final byId = {for (final i in items) i.dhikrId: i};
    final named = [for (final id in ids) ?byId[id]];
    final moved = {for (final i in named) i.dhikrId};
    var next = 0;
    await _writeMyWird([
      for (final i in items) moved.contains(i.dhikrId) ? named[next++] : i,
    ]);
  });

  Future<void> _writeMyWird(List<MyWirdItem> items) async {
    for (final (position, item) in items.indexed) {
      await into(myWirdItems)
          .insertOnConflictUpdate(item.copyWith(position: position));
    }
  }

  /// Puts [adhkar], each with its number of times, in place of the whole wird.
  Future<void> replaceMyWird(Iterable<(String, int)> adhkar) =>
      transaction(() async {
        await _clearMyWird();
        await addToMyWird(adhkar);
      });

  /// Puts the wird back as [items] had it, as read by [myWird] before.
  Future<void> restoreMyWird(List<MyWirdItem> items) => transaction(() async {
    await _clearMyWird();
    await _writeMyWird(items);
  });

  Future<void> _clearMyWird() =>
      (delete(myWirdItems)..where((t) => t.wird.equals(myWirdId))).go();

  Future<MyWirdDay?> myWirdDay(String day) =>
      (select(myWirdDays)
            ..where((t) => t.wird.equals(myWirdId) & t.day.equals(day)))
          .getSingleOrNull();

  SimpleSelectStatement<$MyWirdCountsTable, MyWirdCount> _myWirdCounts(
    String day,
  ) =>
      select(myWirdCounts)
        ..where((t) => t.wird.equals(myWirdId) & t.day.equals(day));

  Future<List<MyWirdCount>> myWirdCountsOn(String day) =>
      _myWirdCounts(day).get();

  Stream<List<MyWirdCount>> watchMyWirdCountsOn(String day) =>
      _myWirdCounts(day).watch();

  Future<void> saveMyWirdPosition(String day, String currentId) =>
      into(myWirdDays).insert(
        MyWirdDaysCompanion.insert(
          wird: myWirdId,
          day: day,
          currentId: Value(currentId),
        ),
        onConflict: DoUpdate(
          (_) => MyWirdDaysCompanion(currentId: Value(currentId)),
        ),
      );

  /// As [saveStep], for the wird of the user.
  Future<void> saveMyWirdStep({
    required String day,
    required String dhikrId,
    required int count,
    required bool skipped,
    required String currentId,
  }) => transaction(() async {
    await into(myWirdCounts).insertOnConflictUpdate(
      MyWirdCountsCompanion.insert(
        wird: myWirdId,
        day: day,
        dhikrId: dhikrId,
        count: count,
        skipped: Value(skipped),
      ),
    );
    await saveMyWirdPosition(day, currentId);
  });

  Future<void> completeMyWird(String day, DateTime at) =>
      (update(myWirdDays)..where(
            (t) =>
                t.wird.equals(myWirdId) &
                t.day.equals(day) &
                t.completedAt.isNull(),
          ))
          .write(MyWirdDaysCompanion(completedAt: Value(at)));

  /// Starts the day over. It stays marked as completed.
  Future<void> restartMyWird(String day) => transaction(() async {
    await (delete(
      myWirdCounts,
    )..where((t) => t.wird.equals(myWirdId) & t.day.equals(day))).go();
    await (update(myWirdDays)
          ..where((t) => t.wird.equals(myWirdId) & t.day.equals(day)))
        .write(const MyWirdDaysCompanion(currentId: Value(null)));
  });
}

/// Overridden in main() and in tests.
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider must be overridden'),
);
