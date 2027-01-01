/// Which topics this phone listens to, and keeping them so. The server sends to
/// topics only: it never learns the number of a phone (server/src/app.ts uses
/// the same names).
library;

import 'dart:async';
import 'dart:convert';

import 'package:adhkari/core/database.dart';

/// The topics in force, as a list; empty while push is off.
const pushTopicsKey = 'pushTopics';

/// "1" from the first start of the service until its number is thrown away,
/// also when no topic could be subscribed.
const pushStartedKey = 'pushStarted';

/// In [pushStartedKey]: push was turned off and the number is still to be
/// thrown away.
const pushOwed = 'off';

/// Why the last try failed, as a [PushProblem] code that names nobody; empty
/// after one that worked.
const pushErrorKey = 'pushError';

abstract final class PushProblem {
  /// A phone without the services of Google.
  static const noServices = 'noServices';

  /// The service could not be reached, or took too long.
  static const network = 'network';
  static const other = 'other';
}

String pushProblemOf(Object error) {
  if (error is TimeoutException) return PushProblem.network;
  final words = '$error';
  if (words.contains('MISSING_INSTANCEID_SERVICE')) {
    return PushProblem.noServices;
  }
  if (words.contains('SERVICE_NOT_AVAILABLE') || words.contains('network')) {
    return PushProblem.network;
  }
  return PushProblem.other;
}

/// How long to wait before trying again while the app stays open: the network
/// may have come back.
Duration pushRetryAfter(int tries) => switch (tries) {
  0 => const Duration(seconds: 30),
  1 => const Duration(minutes: 2),
  _ => const Duration(minutes: 10),
};

/// A push that arrived while the app is on the screen.
class PushedMessage {
  const PushedMessage({
    required this.id,
    required this.title,
    required this.body,
    this.action = '',
  });

  /// The id of the message of the owner; "test" for a test send.
  final String id;
  final String title;
  final String body;
  final String action;
}

/// What the settings say about instant news.
enum NewsState {
  off,
  muted,
  noPermission,
  channelBlocked,
  noServices,
  notRegistered,
  working,
}

/// [hasServices] is asked only when the phone is not registered, null when it
/// was not asked.
NewsState newsState({
  required bool on,
  required bool muted,
  required bool allowed,
  required bool channelBlocked,
  required bool registered,
  String problem = '',
  bool? hasServices,
}) {
  if (muted) return NewsState.muted;
  if (!on) return NewsState.off;
  if (!allowed) return NewsState.noPermission;
  if (channelBlocked) return NewsState.channelBlocked;
  if (registered && problem.isEmpty) return NewsState.working;
  if (hasServices == false || problem == PushProblem.noServices) {
    return NewsState.noServices;
  }
  return NewsState.notRegistered;
}

/// How long the push service may take before it is left for the next time.
const pushTimeLimit = Duration(seconds: 20);

/// The topic of the phones that want to hear of new items of the library.
const libraryTopic = 'library';

/// The trial app ("dev") listens to the test topics only, never to those of
/// real users.
List<String> pushTopics({
  required bool ios,
  required bool dev,
  required String language,
  required String version,
  required bool library,
}) {
  final platform = ios ? 'ios' : 'android';
  return dev
      ? ['test', 'test-$platform']
      : [
          'all',
          platform,
          'lang-$language',
          'ver-$platform-$language-$version',
          if (library) libraryTopic,
        ];
}

/// The way to the push service. Tests replace it.
abstract interface class PushGateway {
  /// Starts the service, from which moment the phone has a number for
  /// notifications.
  Future<void> enable();

  Future<void> subscribe(String topic);

  Future<void> unsubscribe(String topic);

  /// Throws the number away and starts no new one.
  Future<void> disable();

  /// [onOpen] gets the action of a tapped notification, also of one that
  /// started the app; [onForeground] gets one that arrives while the app is on
  /// the screen; [onNewNumber] is told when the number of the phone changes,
  /// which ends its subscriptions. Only after [enable].
  void listen({
    required void Function(String action) onOpen,
    required void Function(PushedMessage message) onForeground,
    required void Function() onNewNumber,
  });
}

Future<List<String>> readPushTopics(AppDatabase db) async {
  try {
    final stored = jsonDecode(await db.readValue(pushTopicsKey) ?? '[]');
    return stored is List ? stored.whereType<String>().toList() : const [];
  } on FormatException {
    return const [];
  }
}

/// Whether a message sent by push reaches this phone.
Future<bool> readPushed(AppDatabase db) async =>
    await db.readValue(pushStartedKey) != pushOwed &&
    (await readPushTopics(db)).isNotEmpty;

/// The sync that is running, with those waiting behind it; null when none is.
Future<void>? _queue;

/// One sync at a time, in the order asked for.
Future<void> _inTurn(Future<void> Function() sync) {
  final before = _queue;
  final next = before == null
      ? sync()
      : before.then((_) => sync(), onError: (Object _) => sync());
  _queue = next;
  next.whenComplete(() {
    if (identical(_queue, next)) _queue = null;
  }).ignore();
  return next;
}

/// Brings the subscriptions in line: [topics] while [wanted], else none and no
/// number. Before the user wants notifications the service is not even started.
/// With [again] every topic is asked for once more: a phone can lose its
/// subscriptions without the app hearing of it. False when something is left
/// for the next time, and why is kept under [pushErrorKey].
Future<bool> syncPush(
  AppDatabase db,
  PushGateway gateway, {
  required bool wanted,
  required List<String> topics,
  bool again = false,
  Duration limit = pushTimeLimit,
}) async {
  var done = true;
  await _inTurn(() async {
    final now = (await readPushTopics(db)).toSet();
    Future<void> keep() => db.writeValue(pushTopicsKey, jsonEncode([...now]));
    try {
      final started = await db.readValue(pushStartedKey);
      if (!wanted) {
        if (started != '1' && started != pushOwed) return;
        // Written first: if the service cannot be reached it is still owed.
        await db.writeValue(pushStartedKey, pushOwed);
        // Deleting the number ends every subscription, so none is ended one by
        // one: that would need the network once more, and a number again.
        await gateway.disable().timeout(limit);
        now.clear();
        await keep();
        await db.writeValue(pushStartedKey, '0');
        await db.writeValue(pushErrorKey, '');
        return;
      }
      if (started == pushOwed) {
        // The number may or may not be gone: what is wanted is asked for again.
        now.removeAll(topics);
        await keep();
      }
      await db.writeValue(pushStartedKey, '1');
      await gateway.enable().timeout(limit);
      for (final topic in {...now}.difference(topics.toSet())) {
        await gateway.unsubscribe(topic).timeout(limit);
        now.remove(topic);
        await keep();
      }
      for (final topic in topics) {
        if (!again && now.contains(topic)) continue;
        await gateway.subscribe(topic).timeout(limit);
        now.add(topic);
        await keep();
      }
      await db.writeValue(pushErrorKey, '');
    } on Object catch (e) {
      // No network, or no number yet: tried again.
      done = false;
      await db.writeValue(pushErrorKey, pushProblemOf(e));
    }
  });
  return done;
}
