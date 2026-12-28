import 'dart:convert';

import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/settings/backup.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

void main() {
  final now = DateTime(2026, 3, 10, 8);

  Future<AppDatabase> filled() async {
    final db = memoryDatabase();
    await db.saveStep(
      day: '2026-03-10',
      kind: WirdKind.morning,
      dhikrId: 'a',
      count: 2,
      skipped: false,
      currentId: 'a',
    );
    await db.markCompleted('2026-03-10', WirdKind.morning, now);
    await db.setFavorite('b', now, on: true);
    await db.saveMemoCard('c', 2, '2026-03-17');
    await db.addTasbih(now, 40, null);
    await db.writeValue(
      AppSettings.storageKey,
      jsonEncode(const AppSettings(fontSize: 40).toJson()),
    );
    return db;
  }

  test('a backup restores everything on another device', () async {
    final db = await filled();
    final file = await exportBackup(db, now);
    final other = memoryDatabase();
    await other.setFavorite('old', now, on: true);
    await importBackup(other, file);

    expect(await exportBackup(other, now), file);
    expect(await other.watchFavorites().first, {'b'});
    expect((await AppSettings.load(other)).fontSize, 40);
    await db.close();
    await other.close();
  });

  test('a damaged file changes nothing', () async {
    final db = await filled();
    final good = await exportBackup(db, now);
    String broken(void Function(Map<String, dynamic>) edit) {
      final json = jsonDecode(good) as Map<String, dynamic>;
      edit(json);
      return jsonEncode(json);
    }

    for (final source in [
      '',
      'not json',
      '[]',
      '{}',
      good.substring(0, good.length ~/ 2),
      broken((j) => j['app'] = 'other'),
      broken((j) => j['backup_version'] = 99),
      broken((j) => j.remove('counts')),
      broken((j) => j['counts'][0]['count'] = 'two'),
      broken((j) => j['counts'][0]['count'] = -1),
      broken((j) => j['sessions'][0]['day'] = '2026-13-45'),
      broken((j) => j['sessions'][0]['selectedIds'] = 'x'),
    ]) {
      await expectLater(
        importBackup(db, source),
        throwsA(isA<InvalidBackup>()),
      );
      expect(await exportBackup(db, now), good);
    }
    await db.close();
  });

  test('damaged settings fall back to the defaults', () async {
    final db = memoryDatabase();
    await db.writeValue(
      AppSettings.storageKey,
      '{"fontSize": 900, "haptics": 3}',
    );
    final settings = await AppSettings.load(db);
    expect(settings.fontSize, AppSettings.maxFontSize);
    expect(settings.haptics, isTrue);
    await db.writeValue(AppSettings.storageKey, 'nonsense');
    expect((await AppSettings.load(db)).fontSize, 26);
    await db.close();
  });
}
