import 'dart:io';

import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/sync.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/features/session/session_state.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

void main() {
  const kind = WirdKind.morning;
  final wird = devContent.of(kind);

  SessionState fresh() => SessionState(
    kind: kind,
    day: '2026-03-10',
    items: [for (final d in wird) SessionItem(d)],
  );

  group('counting rules', () {
    test('a dhikr never counts past its number', () {
      var s = fresh();
      for (var i = 0; i < s.current.dhikr.repeat + 5; i++) {
        s = s.increment();
      }
      expect(s.current.count, s.current.dhikr.repeat);
    });

    test('undo takes back counts across adhkar, down to zero', () {
      var s = fresh();
      while (s.index < 3) {
        s = s.increment();
        if (s.current.isComplete) s = s.advance();
      }
      while (s.canUndo) {
        s = s.undo();
      }
      expect(s.index, 0);
      expect(s.items.every((i) => i.count == 0), isTrue);
      expect(s.undo(), same(s));
    });

    test('skipped adhkar can be read later', () {
      var s = fresh().skip();
      expect(s.index, 1);
      expect(s.skippedCount, 1);
      while (!s.finished) {
        s = s.increment();
        if (s.current.isComplete) s = s.advance();
      }
      expect(s.completeCount, wird.length - 1);
      s = s.reopenSkipped();
      expect(s.index, 0);
      expect(s.finished, isFalse);
      expect(s.skippedCount, 0);
    });
  });

  group('storage', () {
    late Directory dir;
    late File file;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('adhkari');
      file = File('${dir.path}/test.db');
    });
    tearDown(() => dir.deleteSync(recursive: true));

    Future<(ProviderContainer, SessionController)> open(
      AppDatabase db, {
      int Function()? onSync,
      DateTime? now,
      AppSettings settings = const AppSettings(),
    }) async {
      final app = TestApp(db: db, now: now, settings: settings);
      final container = ProviderContainer(
        overrides: [
          ...app.overrides,
          syncProvider.overrideWithValue(() async => onSync?.call()),
        ],
      );
      container.listen(sessionProvider(kind), (_, _) {});
      await container.read(sessionProvider(kind).future);
      return (container, container.read(sessionProvider(kind).notifier));
    }

    test('every count is on disk as soon as it is made', () async {
      final db = AppDatabase(NativeDatabase(file));
      final (container, controller) = await open(db);
      for (var i = 0; i < 12; i++) {
        await controller.count();
        // A second connection sees only what a killed app would leave behind.
        final other = AppDatabase(NativeDatabase(file));
        final counts = await other.countsOf('2026-03-10', kind);
        expect(counts.fold(0, (sum, c) => sum + c.count), i + 1);
        await other.close();
      }
      container.dispose();
      await db.close();
    });

    test('reopens at the same dhikr and count', () async {
      final db = AppDatabase(NativeDatabase(file));
      final (first, controller) = await open(db);
      for (var i = 0; i < 9; i++) {
        await controller.count();
      }
      final before = first.read(sessionProvider(kind)).requireValue;
      first.dispose();
      final (second, _) = await open(db);
      final after = second.read(sessionProvider(kind)).requireValue;
      expect(after.index, before.index);
      expect(after.items.map((i) => i.count), before.items.map((i) => i.count));
      second.dispose();
      await db.close();
    });

    test('completing marks the day once and syncs', () async {
      final db = memoryDatabase();
      var syncs = 0;
      final (container, controller) = await open(db, onSync: () => ++syncs);
      while (!container.read(sessionProvider(kind)).requireValue.finished) {
        await controller.count();
      }
      expect(await db.completedOn('2026-03-10'), {kind});
      expect(syncs, 1);

      await controller.restart();
      final again = container.read(sessionProvider(kind)).requireValue;
      expect(again.finished, isFalse);
      expect(again.completeCount, 0);
      expect(await db.completedOn('2026-03-10'), {kind});
      container.dispose();
      await db.close();
    });

    test('a new day starts empty', () async {
      final db = memoryDatabase();
      final (first, controller) = await open(db);
      await controller.count();
      first.dispose();
      final (second, _) = await open(db, now: DateTime(2026, 3, 11, 5));
      final state = second.read(sessionProvider(kind)).requireValue;
      expect(state.items.every((i) => i.count == 0), isTrue);
      second.dispose();
      await db.close();
    });
  });
}
