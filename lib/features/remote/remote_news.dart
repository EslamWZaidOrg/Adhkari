/// The notification a phone makes by itself, from the background job, for a
/// message that no push brings it.
library;

import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/push/push_sync.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/remote/remote_store.dart';

/// Each message once, however many came that day, and only while the user
/// wants news.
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
  final done = {
    ...await readIds(db, remoteNotifiedKey),
    ...await readIds(db, remoteHandledKey),
  };
  final pushed = await readPushed(db);
  while (true) {
    final message = messageToNotify(
      app,
      platform: platform,
      version: version,
      now: now,
      done: done,
      pushed: pushed,
    );
    if (message == null) return;
    await show(message);
    done.add(message.id);
    await addId(db, remoteNotifiedKey, message.id);
  }
}
