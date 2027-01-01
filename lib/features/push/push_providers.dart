import 'package:adhkari/core/app_info.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/push/push_sync.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Null while this copy of the app has no Firebase values, as in tests. Set by
/// main().
final pushGatewayProvider = Provider<PushGateway?>((_) => null);

/// The trial app listens to the test topics only.
final pushDevProvider = Provider<bool>((_) => appFlavor != 'prod');

/// Brings push in line with the news switch and the permission.
Future<void> syncPushNow(
  WidgetRef ref, {
  required void Function(String action) onOpen,
  required void Function() onForeground,
}) async {
  final gateway = ref.read(pushGatewayProvider);
  if (gateway == null) return;
  final db = ref.read(databaseProvider);
  final settings = ref.read(settingsProvider);
  final reminders = ref.read(reminderServiceProvider);
  final dev = ref.read(pushDevProvider);
  final wanted =
      settings.instantNews && !settings.muted && await reminders.isAllowed();
  if (wanted) {
    await reminders.createNewsChannel(
      lookupAppLocalizations(settings.language.locale),
    );
  }
  await syncPush(
    db,
    gateway,
    wanted: wanted,
    topics: pushTopics(
      ios: isIOS,
      dev: dev,
      language: settings.language.code,
      version: appVersion,
    ),
  );
  if (wanted) gateway.listen(onOpen: onOpen, onForeground: onForeground);
}
