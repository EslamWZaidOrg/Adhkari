/// The inbox and the plan it fills from, in the key-value store of the phone.
/// Every change reads and writes in one transaction, since the background job
/// writes here too.
library;

import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/inbox.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/features/push/push_sync.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/remote/remote_app.dart';

const inboxKey = 'inbox';
const inboxPlanKey = 'inboxPlan';

Future<void> updateInbox(AppDatabase db, Inbox Function(Inbox) change) =>
    db.transaction(() async {
      final stored = await db.readValue(inboxKey);
      final next = encodeInbox(change(parseInbox(stored)));
      // Also an empty one is kept: it tells the first time from the later ones.
      if (next != stored) {
        await db.writeValue(inboxKey, next);
      }
    });

/// The messages of the owner, as the last answer of the server has them.
Future<void> storeMessages(
  AppDatabase db,
  RemoteApp app, {
  required String platform,
  required String version,
  required DateTime now,
}) async {
  // What ended before the app was there is no news to who has just installed it.
  final first = await db.readValue(inboxKey) == null;
  InboxEntry entry(RemoteMessage m) => InboxEntry(
    id: messageEntryId(m.id),
    kind: InboxKind.message,
    // A phone whose clock is behind would hide it until later.
    at: m.startsAt.isAfter(now) ? now.toUtc() : m.startsAt.toUtc(),
    title: m.titleAr,
    body: m.bodyAr,
    titleEn: m.titleEn,
    bodyEn: m.bodyEn,
    source: m.source,
    payload: NotificationTarget.messagePayload(m.action),
    until: m.endsAt.toUtc(),
    read: first && !m.endsAt.isAfter(now),
  );
  final all = [...app.messages, ...?app.past];
  await updateInbox(
    db,
    (inbox) => mergeMessages(
      inbox,
      listed: {for (final m in all) messageEntryId(m.id)},
      fitting: [
        for (final m in all)
          if (m.fits(platform: platform, version: version) &&
              // A clock may be some way behind the server.
              m.startsAt.isBefore(now.add(const Duration(days: 1))))
            entry(m),
      ],
      complete: app.past != null,
      cut: app.pastCut,
      now: now,
    ),
  );
}

/// Takes the reminders that were due from the plan into the inbox. Without the
/// permission for notifications none of them was shown.
Future<void> collectDue(
  AppDatabase db,
  DateTime now, {
  required bool allowed,
}) => db.transaction(() async {
  final plan = parseInboxPlan(await db.readValue(inboxPlanKey));
  final (:due, :later) = dueOfPlan(plan, now);
  if (due.isEmpty) return;
  await db.writeValue(inboxPlanKey, encodeInboxPlan(later));
  if (allowed) await updateInbox(db, (inbox) => addToInbox(inbox, due, now));
});

/// Keeps what is planned now, after what was due of the plan before it.
Future<void> keepInboxPlan(
  AppDatabase db,
  Iterable<InboxEntry> planned,
  DateTime now, {
  required bool allowed,
}) => db.transaction(() async {
  await collectDue(db, now, allowed: allowed);
  final next = encodeInboxPlan([
    if (allowed)
      for (final e in planned)
        if (e.at.isAfter(now)) e,
  ]);
  if (next != await db.readValue(inboxPlanKey)) {
    await db.writeValue(inboxPlanKey, next);
  }
});

const _announcedSinceKey = 'announcedSince';

/// Since when the pushes of the library reach this phone; null while they do
/// not.
Future<DateTime?> pushedLibrarySince(AppDatabase db, DateTime now) async {
  final reached =
      await readPushed(db) && (await readPushTopics(db)).contains(libraryTopic);
  final stored = await db.readValue(_announcedSinceKey) ?? '';
  final since = DateTime.tryParse(stored);
  if (!reached) {
    if (stored.isNotEmpty) await db.writeValue(_announcedSinceKey, '');
    return null;
  }
  if (since != null) return since;
  await db.writeValue(_announcedSinceKey, now.toUtc().toIso8601String());
  return now.toUtc();
}

/// Whether the push about [news] reached a phone that gets them since [since].
bool wasPushed(PushedNews? news, DateTime? since) =>
    news != null &&
    since != null &&
    // The two clocks may be some way apart.
    news.at.isAfter(since.subtract(const Duration(hours: 1)));

/// Lists what was pushed, once for each push, whether the phone showed it while
/// the app was shut or not.
Future<void> storeAnnounced(
  AppDatabase db,
  Iterable<LibraryItem> items,
  DateTime now,
) async {
  final since = await pushedLibrarySince(db, now);
  final entries = [
    for (final item in items)
      if (item.announced case final news? when wasPushed(news, since))
        InboxEntry(
          id: 'l:${news.id}',
          kind: InboxKind.library,
          at: news.at.isAfter(now) ? now.toUtc() : news.at,
          title: news.text,
          payload: NotificationTarget.libraryPayload(news.one ? item.id : ''),
        ),
  ];
  if (entries.isEmpty) return;
  await updateInbox(db, (inbox) => addToInbox(inbox, entries, now));
}

/// The news of the library that the phone has just told of.
Future<void> storeLibraryNews(
  AppDatabase db, {
  required String id,
  required String title,
  required String body,
  required String payload,
  required DateTime now,
}) => updateInbox(
  db,
  (inbox) => addToInbox(inbox, [
    InboxEntry(
      id: 'l:$id',
      kind: InboxKind.library,
      at: now.toUtc(),
      title: title,
      body: body,
      payload: payload,
    ),
  ], now),
);
