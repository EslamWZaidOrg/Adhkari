/// Firebase Cloud Messaging, and nothing else of Firebase. The number of the
/// phone is never read, shown, kept or sent by the app: Firebase keeps it.
library;

import 'dart:async';

import 'package:adhkari/core/host.dart';
import 'package:adhkari/features/push/push_config.dart';
import 'package:adhkari/features/push/push_sync.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

class FirebaseGateway implements PushGateway {
  FirebaseGateway(this.config);

  final PushConfig config;
  bool _listening = false;

  Future<FirebaseMessaging> _messaging() async {
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: config.apiKey,
        appId: config.appId,
        messagingSenderId: config.senderId,
        projectId: config.projectId,
      ),
    );
    return FirebaseMessaging.instance;
  }

  @override
  Future<void> enable() async {
    final messaging = await _messaging();
    // Off in the manifest and Info.plist: on only once the user wants news.
    await messaging.setAutoInitEnabled(true);
    if (!isIOS) return;
    // Apple answers a moment later, and nothing can be subscribed before.
    for (var i = 0; i < 10 && await messaging.getAPNSToken() == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }

  @override
  Future<void> subscribe(String topic) async =>
      (await _messaging()).subscribeToTopic(topic);

  @override
  Future<void> unsubscribe(String topic) async =>
      (await _messaging()).unsubscribeFromTopic(topic);

  @override
  Future<void> disable() async {
    final messaging = await _messaging();
    await messaging.setAutoInitEnabled(false);
    // The replacement, unregister(), is for sending to one phone by its id,
    // which this app never does: topics hang on the token.
    // ignore: deprecated_member_use
    await messaging.deleteToken();
  }

  @override
  void listen({
    required void Function(String action) onOpen,
    required void Function() onForeground,
  }) {
    if (_listening || Firebase.apps.isEmpty) return;
    _listening = true;
    void open(RemoteMessage? message) {
      final action = message?.data['action'];
      if (action is String) onOpen(action);
    }

    FirebaseMessaging.onMessageOpenedApp.listen(open);
    FirebaseMessaging.onMessage.listen((_) => onForeground());
    unawaited(
      FirebaseMessaging.instance.getInitialMessage().then(
        open,
        onError: (Object _) {},
      ),
    );
  }
}
