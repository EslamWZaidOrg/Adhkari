import 'package:adhkari/core/inbox.dart';
import 'package:adhkari/features/inbox/inbox_store.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/remote.dart';

final now = DateTime(2026, 3, 10, 12);

InboxEntry entry(
  String id, {
  InboxKind kind = InboxKind.wird,
  DateTime? at,
  DateTime? until,
}) => InboxEntry(
  id: id,
  kind: kind,
  at: (at ?? now.subtract(const Duration(hours: 1))).toUtc(),
  title: 'title $id',
  until: until,
);

Inbox merge(
  Inbox inbox,
  List<InboxEntry> server, {
  bool complete = true,
  DateTime? cut,
  Set<String>? listed,
}) => mergeMessages(
  inbox,
  listed: listed ?? {for (final e in server) e.id},
  fitting: server,
  complete: complete,
  cut: cut,
  now: now,
);

List<String> ids(Inbox inbox) => [for (final e in inbox.entries) e.id]..sort();

void main() {
  InboxEntry message(String id, {DateTime? until}) => entry(
    id,
    kind: InboxKind.message,
    until: until ?? now.add(const Duration(days: 1)),
  );

  test('a message that comes twice is one entry and stays read', () {
    var inbox = merge(const Inbox(), [message('m:a')]);
    inbox = markInboxRead(inbox, now);
    inbox = merge(inbox, [message('m:a'), message('m:a')]);
    expect(ids(inbox), ['m:a']);
    expect(inbox.entries.single.read, isTrue);
  });

  test('a message the server no longer names was withdrawn', () {
    final before = merge(const Inbox(), [message('m:a'), message('m:b')]);
    expect(ids(merge(before, [message('m:a')])), ['m:a']);
    // A reminder of the phone is not the server's to take.
    final own = addToInbox(before, [entry('p:1')], now);
    expect(ids(merge(own, const [])), ['p:1']);
  });

  test('one that ended before a cut list begins is kept', () {
    final old = message('m:old', until: now.subtract(const Duration(days: 9)));
    final late = message(
      'm:late',
      until: now.subtract(const Duration(days: 1)),
    );
    final before = merge(const Inbox(), [old, late]);
    final after = merge(
      before,
      const [],
      cut: now.subtract(const Duration(days: 5)),
    );
    expect(ids(after), ['m:old']);
  });

  test('a server without past messages withdraws only running ones', () {
    final ended = message('m:e', until: now.subtract(const Duration(days: 1)));
    final before = merge(const Inbox(), [ended, message('m:r')]);
    expect(ids(merge(before, const [], complete: false)), ['m:e']);
  });

  test('what was removed does not come back, and undo brings it', () {
    var inbox = merge(const Inbox(), [message('m:a')]);
    final taken = inbox.entries;
    inbox = removeFromInbox(inbox, {'m:a'});
    inbox = merge(parseInbox(encodeInbox(inbox)), [message('m:a')]);
    expect(inbox.entries, isEmpty);
    inbox = restoreToInbox(inbox, taken, now);
    expect(ids(inbox), ['m:a']);
    expect(inbox.deleted, isEmpty);
  });

  test('a damaged value is an empty inbox, a bad entry is left out', () {
    for (final stored in [null, '', 'x{', '[]', '{"entries":5}']) {
      expect(parseInbox(stored).entries, isEmpty);
    }
    final some = parseInbox(
      '{"entries":[1,{"id":"a"},'
      '{"id":"b","kind":"wird","at":"2026-03-10T00:00:00Z","title":"t",'
      '"body":7}],"deleted":[2,"c"]}',
    );
    expect(ids(some), ['b']);
    expect(some.deleted, ['c']);
    expect(parseInboxPlan('nonsense'), isEmpty);
  });

  test('older than thirty days is dropped and lines stop at a hundred', () {
    final inbox = addToInbox(const Inbox(), [
      entry('old', at: now.subtract(const Duration(days: 31))),
      for (var i = 0; i < 130; i++)
        entry(
          'n$i',
          kind: InboxKind.message,
          at: now.subtract(Duration(hours: i + 1)),
        ),
    ], now);
    expect(inbox.entries, hasLength(inboxLimit));
    expect(inboxLines(inbox.entries, now).first.newest.id, 'n0');
    expect(ids(inbox), isNot(contains('old')));
  });

  test('three of a kind on a day are one line, after the messages', () {
    DateTime at(int hour, [int day = 10]) => DateTime(2026, 3, day, hour);
    final lines = inboxLines([
      entry('p1', kind: InboxKind.prayer, at: at(5)),
      entry('p2', kind: InboxKind.prayer, at: at(11)),
      entry('p3', kind: InboxKind.prayer, at: at(9)),
      entry('w1', at: at(6)),
      entry('w2', at: at(7)),
      entry('m', kind: InboxKind.message, at: at(4)),
      entry('y', kind: InboxKind.message, at: at(23, 9)),
    ], now);
    expect(
      [for (final l in lines) '${l.newest.id} ${l.count}'],
      ['m 1', 'p2 3', 'w2 1', 'w1 1', 'y 1'],
    );
  });

  test('a clock set back hides what is ahead and keeps it', () {
    final inbox = addToInbox(const Inbox(), [entry('a')], now);
    final back = now.subtract(const Duration(days: 2));
    expect(inboxLines(inbox.entries, back), isEmpty);
    expect(ids(pruneInbox(markInboxRead(inbox, back), back)), ['a']);
    expect(markInboxRead(inbox, back).entries.single.read, isFalse);
  });

  test('the spoken dhikr of the iPhone never gets in', () {
    expect(isInboxNotification(2099), isTrue);
    expect(isInboxNotification(2100), isFalse);
    expect(isInboxNotification(2199), isFalse);
  });

  group('the plan', () {
    final soon = entry('p:1', at: now.add(const Duration(hours: 1)));
    final later = entry('p:2', at: now.add(const Duration(hours: 5)));

    test('becomes an entry only once its time has passed', () async {
      final db = memoryDatabase();
      await keepInboxPlan(db, [soon, later], now, allowed: true);
      expect(await db.readValue(inboxKey), isNull);
      final then = now.add(const Duration(hours: 2));
      // Planned again, without the one that rang.
      await keepInboxPlan(db, [later], then, allowed: true);
      await collectDue(db, then, allowed: true);
      expect(ids(parseInbox(await db.readValue(inboxKey))), ['p:1']);
      expect(parseInboxPlan(await db.readValue(inboxPlanKey)), hasLength(1));
      await db.close();
    });

    test('a cancelled reminder never gets in', () async {
      final db = memoryDatabase();
      await keepInboxPlan(db, [soon], now, allowed: true);
      await keepInboxPlan(db, const [], now, allowed: true);
      await collectDue(db, now.add(const Duration(days: 1)), allowed: true);
      expect(await db.readValue(inboxKey), isNull);
      await db.close();
    });

    test('without the permission nothing was shown', () async {
      final db = memoryDatabase();
      await keepInboxPlan(db, [soon], now, allowed: false);
      await collectDue(db, now.add(const Duration(days: 1)), allowed: true);
      await keepInboxPlan(db, [soon], now, allowed: true);
      await collectDue(db, now.add(const Duration(days: 1)), allowed: false);
      expect(await db.readValue(inboxKey), isNull);
      await db.close();
    });
  });

  test(
    'messages of an answer: for this phone, and the ended ones too',
    () async {
      final db = memoryDatabase();
      final app = parseRemoteApp(
        appJson(
          messages: [
            messageJson('live'),
            messageJson('iphone', extra: {'platform': 'ios'}),
          ],
        ),
      )!;
      final past = parseRemoteApp(
        '{"schema":1,"messages":[],"past":[],"pastCut":"2026-03-01T00:00:00Z"}',
      )!;
      expect(past.past, isEmpty);
      expect(past.pastCut, DateTime.utc(2026, 3));
      expect(app.past, isNull);
      Future<List<String>> store(RemoteApp app) async {
        await storeMessages(
          db,
          app,
          platform: 'android',
          version: '2.0.0',
          now: now,
        );
        return ids(parseInbox(await db.readValue(inboxKey)));
      }

      expect(await store(app), ['m:live']);
      // Ended, and named among the past ones.
      expect(await store(RemoteApp(past: app.messages)), ['m:live']);
      expect(await store(const RemoteApp(past: [])), isEmpty);
      await db.close();
    },
  );

  test(
    'a new install does not call old messages new, later ones it does',
    () async {
      final db = memoryDatabase();
      RemoteApp past(List<String> ids) => RemoteApp(
        past: parseRemoteApp(
          appJson(
            messages: [
              for (final id in ids)
                messageJson(id, extra: {'endsAt': '2026-03-10T09:00:00Z'}),
            ],
          ),
        )!.messages,
      );
      Future<Map<String, bool>> store(RemoteApp app) async {
        await storeMessages(
          db,
          app,
          platform: 'android',
          version: '2.0.0',
          now: now,
        );
        final inbox = parseInbox(await db.readValue(inboxKey));
        return {for (final e in inbox.entries) e.id: e.read};
      }

      expect(await store(past(['old'])), {'m:old': true});
      // Came and ended while the app was closed.
      expect(await store(past(['old', 'missed'])), {
        'm:old': true,
        'm:missed': false,
      });
      await db.close();
    },
  );
}
