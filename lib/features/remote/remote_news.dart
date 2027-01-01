/// The notification a phone makes by itself, from the background job, for a
/// message that no push brings it.
library;

import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/push/push_sync.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/remote/remote_store.dart';

const remoteNotifiedDayKey = 'remoteNotifiedDay';

/// At most one a day, and only while the user wants news.
Future<void> checkRemoteNews({
  required AppDatabase db,
  required AppSettings settings,
  required RemoteApp app,
  required String platform,
  required String version,
  required DateTime now,
  required Future<void> Function(RemoteMessage message) show,
}) async {
  if (settings.muted || !settings.libraryNews || isQuietTime(now)) return;
  final day = settings.dayKeyAt(now);
  if (await db.readValue(remoteNotifiedDayKey) == day) return;
  final message = messageToNotify(
    app,
    platform: platform,
    version: version,
    now: now,
    done: {
      ...await readIds(db, remoteNotifiedKey),
      ...await readIds(db, remoteHandledKey),
    },
    pushed: (await readPushTopics(db)).isNotEmpty,
  );
  if (message == null) return;
  await show(message);
  await addId(db, remoteNotifiedKey, message.id);
  await db.writeValue(remoteNotifiedDayKey, day);
}
