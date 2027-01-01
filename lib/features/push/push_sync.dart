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

Future<void> _queue = Future<void>.value();

/// Brings the subscriptions in line: [topics] while [wanted], else none and no
/// number. Before the user wants notifications the service is not even started.
/// A failure is left for the next time.
Future<void> syncPush(
  AppDatabase db,
  PushGateway gateway, {
  required bool wanted,
  required List<String> topics,
}) => _queue = _queue.then((_) async {
  final now = (await readPushTopics(db)).toSet();
  Future<void> keep() => db.writeValue(pushTopicsKey, jsonEncode([...now]));
  try {
    if (!wanted) {
      if (await db.readValue(pushStartedKey) != '1') return;
      // Deleting the number ends the subscriptions too, should one fail.
      for (final topic in now) {
        await gateway.unsubscribe(topic);
      }
      await gateway.disable();
      now.clear();
      await keep();
      await db.writeValue(pushStartedKey, '0');
      return;
    }
    await db.writeValue(pushStartedKey, '1');
    await gateway.enable();
    for (final topic in {...now}.difference(topics.toSet())) {
      await gateway.unsubscribe(topic);
      now.remove(topic);
      await keep();
    }
    for (final topic in topics) {
      if (now.contains(topic)) continue;
      await gateway.subscribe(topic);
      now.add(topic);
      await keep();
    }
  } on Object {
    // No network, or no number yet: tried again.
  }
});
