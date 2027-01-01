/// Which topics this phone listens to, and keeping them so. The server sends to
/// topics only: it never learns the number of a phone (server/src/app.ts uses
/// the same names).
library;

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

/// How long the push service may take before it is left for the next time.
const pushTimeLimit = Duration(seconds: 20);

/// The trial app ("dev") listens to the test topics only, never to those of
/// real users.
List<String> pushTopics({
  required bool ios,
  required bool dev,
  required String language,
  required String version,
}) {
  final platform = ios ? 'ios' : 'android';
  return dev
      ? ['test', 'test-$platform']
      : ['all', platform, 'lang-$language', 'ver-$platform-$language-$version'];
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
  /// started the app; [onForeground] is told of one that arrives while the app
  /// is on the screen. Only after [enable].
  void listen({
    required void Function(String action) onOpen,
    required void Function() onForeground,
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
/// A failure is left for the next time.
Future<void> syncPush(
  AppDatabase db,
  PushGateway gateway, {
  required bool wanted,
  required List<String> topics,
  Duration limit = pushTimeLimit,
}) => _inTurn(() async {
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
      if (now.contains(topic)) continue;
      await gateway.subscribe(topic).timeout(limit);
      now.add(topic);
      await keep();
    }
  } on Object {
    // No network, or no number yet: tried again.
  }
});
