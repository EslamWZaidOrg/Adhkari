import 'dart:convert';

import 'package:adhkari/core/day_logic.dart';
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

@DriftDatabase(
  tables: [Sessions, Counts, Favorites, MemoCards, TasbihEntries, KeyValues],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'adhkari'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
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

  Future<void> addTasbih(DateTime at, int count, int? target) =>
      into(tasbihEntries).insert(
        TasbihEntriesCompanion.insert(
          finishedAt: at,
          count: count,
          target: Value(target),
        ),
      );

  Future<void> clearTasbihLog() => delete(tasbihEntries).go();
}

/// Overridden in main() and in tests.
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider must be overridden'),
);
