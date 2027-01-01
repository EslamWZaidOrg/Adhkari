import 'package:adhkari/core/app_info.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/push/push_sync.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:adhkari/features/remote/remote_store.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/core/platform.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Null while this copy of the app has no Firebase values, as in tests. Set by
/// main().
final pushGatewayProvider = Provider<PushGateway?>((_) => null);

/// The trial app listens to the test topics only.
final pushDevProvider = Provider<bool>((_) => appFlavor != 'prod');

/// Set once every topic was asked for in this run of the app.
final pushConfirmedProvider = NotifierProvider<PushConfirmed, bool>(
  PushConfirmed.new,
);

class PushConfirmed extends Notifier<bool> {
  @override
  bool build() => false;

  void set({required bool confirmed}) => state = confirmed;
}

/// Raised to have the app try again, by the button of the settings.
final pushRetryProvider = NotifierProvider<PushRetry, int>(PushRetry.new);

class PushRetry extends Notifier<int> {
  @override
  int build() => 0;

  void ask() {
    ref.read(pushConfirmedProvider.notifier).set(confirmed: false);
    state++;
  }
}

/// The topics this phone should be on.
List<String> _topicsOf(Ref ref, AppSettings settings) => pushTopics(
  ios: isIOS,
  dev: ref.read(pushDevProvider),
  language: settings.language.code,
  version: appVersion,
  library: settings.libraryNews,
);

/// How instant news stand on this phone; null where there is no push.
final newsStateProvider = FutureProvider.autoDispose<NewsState?>((ref) async {
  if (ref.watch(pushGatewayProvider) == null) return null;
  final settings = ref.watch(settingsProvider);
  final db = ref.watch(databaseProvider);
  final reminders = ref.watch(reminderServiceProvider);
  final platform = ref.watch(platformProvider);
  final topics = _topicsOf(ref, settings);
  final allowed = await reminders.isAllowed();
  var blocked = false;
  bool? hasServices;
  final registered =
      await db.readValue(pushStartedKey) == '1' &&
      (await readPushTopics(db)).toSet().containsAll(topics);
  final problem = await db.readValue(pushErrorKey) ?? '';
  try {
    blocked = await reminders.isNewsBlocked();
    if (!isIOS && !registered) {
      const services = 'com.google.android.gms';
      hasServices = (await platform.installedPackages([services]))
          .contains(services);
    }
  } on PlatformException {
    // Said as not registered.
  } on MissingPluginException {
    // As above.
  }
  return newsState(
    on: settings.instantNews,
    muted: settings.muted,
    allowed: allowed,
    channelBlocked: blocked,
    registered: registered,
    problem: problem,
    hasServices: hasServices,
  );
}, retry: (_, _) => null);

/// Brings push in line with the news switch and the permission. False when it
/// should be tried again.
Future<bool> syncPushNow(
  WidgetRef ref, {
  required void Function(String action) onOpen,
  required void Function(PushedMessage message) onForeground,
}) async {
  final gateway = ref.read(pushGatewayProvider);
  if (gateway == null) return true;
  final db = ref.read(databaseProvider);
  final settings = ref.read(settingsProvider);
  final reminders = ref.read(reminderServiceProvider);
  final dev = ref.read(pushDevProvider);
  final confirmed = ref.read(pushConfirmedProvider.notifier);
  final retry = ref.read(pushRetryProvider.notifier);
  final again = !ref.read(pushConfirmedProvider);
  final wanted =
      settings.instantNews && !settings.muted && await reminders.isAllowed();
  if (wanted) {
    try {
      await reminders.createNewsChannel(
        lookupAppLocalizations(settings.language.locale),
      );
    } on Object catch (e) {
      // A push still arrives, on the channel of Firebase.
      debugPrint('News channel: $e');
    }
  }
  final done = await syncPush(
    db,
    gateway,
    wanted: wanted,
    again: again,
    topics: pushTopics(
      ios: isIOS,
      dev: dev,
      language: settings.language.code,
      version: appVersion,
      library: settings.libraryNews,
    ),
  );
  if (done && wanted) confirmed.set(confirmed: true);
  if (wanted) {
    gateway.listen(
      onOpen: onOpen,
      onForeground: onForeground,
      onNewNumber: retry.ask,
    );
  }
  return done;
}

/// Shows a push that arrived while the app is open: Android shows none then.
/// A message already told of, by a push or by the phone itself, is not told
/// of again.
Future<void> showPushed(WidgetRef ref, PushedMessage message) async {
  if (isIOS || message.title.isEmpty) return;
  final db = ref.read(databaseProvider);
  final settings = ref.read(settingsProvider);
  final reminders = ref.read(reminderServiceProvider);
  // Every test send is shown.
  final once = message.id.isNotEmpty && message.id != 'test';
  if (once &&
      {
        ...await readIds(db, remoteNotifiedKey),
        ...await readIds(db, remoteHandledKey),
      }.contains(message.id)) {
    return;
  }
  await reminders.showNews(
    id: message.id,
    title: message.title,
    body: message.body,
    action: RemoteAction.parse(message.action),
    l10n: lookupAppLocalizations(settings.language.locale),
  );
  if (once) await addId(db, remoteNotifiedKey, message.id);
}
