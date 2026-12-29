import 'dart:convert';

import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/my_wird.dart';
import 'package:drift/drift.dart';

const _app = 'adhkari';
const _version = 1;

/// Thrown when a file is not a usable backup. Nothing is changed in that case.
class InvalidBackup implements Exception {
  const InvalidBackup();
}

Future<String> exportBackup(AppDatabase db, DateTime now) async {
  Future<List<Map<String, dynamic>>> dump<T extends Table, D extends DataClass>(
    TableInfo<T, D> table,
  ) async => [for (final row in await db.select(table).get()) row.toJson()];

  return const JsonEncoder.withIndent(' ').convert({
    'app': _app,
    'backup_version': _version,
    'created_at': now.toUtc().toIso8601String(),
    'sessions': await dump(db.sessions),
    'counts': await dump(db.counts),
    'favorites': await dump(db.favorites),
    'memo_cards': await dump(db.memoCards),
    'tasbih': await dump(db.tasbihEntries),
    'values': await dump(db.keyValues),
    // Added later: files without them are still read.
    'my_wird': await dump(db.myWirdItems),
    'my_wird_days': await dump(db.myWirdDays),
    'my_wird_counts': await dump(db.myWirdCounts),
  });
}

/// Replaces all data with the content of [source]. The file is read and
/// checked completely before anything is deleted.
Future<void> importBackup(AppDatabase db, String source) async {
  final List<(TableInfo, List<Insertable<dynamic>>)> tables;
  try {
    final json = jsonDecode(source) as Map<String, dynamic>;
    if (json['app'] != _app || json['backup_version'] != _version) {
      throw const InvalidBackup();
    }
    List<D> read<D>(String key, D Function(Map<String, dynamic>) parse) => [
      for (final row in json[key] as List) parse(row as Map<String, dynamic>),
    ];
    final sessions = read('sessions', Session.fromJson);
    final counts = read('counts', Count.fromJson);
    final cards = read('memo_cards', MemoCard.fromJson);
    // A file made before the wird of the user says nothing about it, so what
    // is on the device stays.
    final hasMyWird = json.containsKey('my_wird');
    final items = hasMyWird
        ? read('my_wird', MyWirdItem.fromJson)
        : <MyWirdItem>[];
    final myDays = hasMyWird
        ? read('my_wird_days', MyWirdDay.fromJson)
        : <MyWirdDay>[];
    final myCounts = hasMyWird
        ? read('my_wird_counts', MyWirdCount.fromJson)
        : <MyWirdCount>[];
    final days = [
      ...sessions.map((s) => s.day),
      ...counts.map((c) => c.day),
      ...cards.map((c) => c.dueDay),
      ...myDays.map((d) => d.day),
      ...myCounts.map((c) => c.day),
    ];
    if (days.any((d) => !_isDay(d)) ||
        counts.any((c) => c.count < 0) ||
        cards.any((c) => c.step < 0) ||
        myCounts.any((c) => c.count < 0) ||
        items.any((i) => i.times < 1 || i.times > maxMyWirdTimes)) {
      throw const InvalidBackup();
    }
    for (final session in sessions) {
      if (session.selectedIds case final ids?) {
        (jsonDecode(ids) as List).cast<String>().toList();
      }
    }
    tables = [
      (db.sessions, sessions),
      (db.counts, counts),
      (db.favorites, read('favorites', Favorite.fromJson)),
      (db.memoCards, cards),
      (db.tasbihEntries, read('tasbih', TasbihEntry.fromJson)),
      (db.keyValues, read('values', KeyValue.fromJson)),
      if (hasMyWird) ...[
        (db.myWirdItems, items),
        (db.myWirdDays, myDays),
        (db.myWirdCounts, myCounts),
      ],
    ];
  } on Object {
    throw const InvalidBackup();
  }
  await db.transaction(() async {
    for (final (table, rows) in tables) {
      await db.delete(table).go();
      for (final row in rows) {
        await db.into(table).insertOnConflictUpdate(row);
      }
    }
  });
}

bool _isDay(String text) =>
    RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text) &&
    dayKey(parseDayKey(text)) == text;
