import 'dart:async';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/khatma_code.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/wird_code.dart';
import 'package:adhkari/features/khatma/khatma_received_screen.dart';
import 'package:adhkari/features/my_wird/sender.dart';
import 'package:adhkari/features/reminders/link_opener.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The wird that was received last, as read from its code: what the preview
/// screen shows. Null until something arrives. It is never stored.
final receivedWirdProvider = NotifierProvider<ReceivedWird, WirdCodeResult?>(
  ReceivedWird.new,
);

class ReceivedWird extends Notifier<WirdCodeResult?> {
  @override
  WirdCodeResult? build() => null;

  void show(WirdCodeResult result) => state = result;
}

final wirdInboxProvider = Provider<WirdInbox>((ref) {
  final inbox = WirdInbox(ref);
  ref.onDispose(inbox.dispose);
  return inbox;
});

/// Every way a wird arrives ends here, and leads to the preview screen and
/// nowhere else. Nothing is saved, and the text is never logged.
class WirdInbox {
  WirdInbox(this._ref);

  final Ref _ref;

  /// The preview of what arrived and is not on the screen yet: the
  /// introduction goes first.
  String? _waiting;
  VoidCallback? _stopListening;

  /// Listens for what other apps hand over, and takes what opened the app.
  /// Returns whether there was something.
  Future<bool> start() async {
    if (_stopListening == null) {
      final router = _ref.read(routerProvider).routerDelegate;
      // The end of the introduction is a change of screen.
      router.addListener(_deliver);
      _stopListening = () => router.removeListener(_deliver);
      _ref.read(platformProvider).onIncoming = () => unawaited(_take());
    }
    return _take();
  }

  void dispose() => _stopListening?.call();

  Future<bool> _take() async {
    final String? text;
    try {
      text = await _ref.read(platformProvider).takeIncomingText();
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
    if (text == null) return false;
    if (findKhatmaCode(text) case final khatma?) {
      openKhatma(khatma);
    } else {
      open(findWirdCode(text));
    }
    return true;
  }

  /// Shows [result] on the preview screen, now or after the introduction.
  void open(WirdCodeResult result) {
    _ref.read(receivedWirdProvider.notifier).show(result);
    if (result case SharedWird(:final entries)) {
      final content = _ref.read(contentProvider);
      _ref.read(replyOwedProvider.notifier).owe({
        for (final e in entries)
          if (content.byId(e.id) != null) e.id,
      });
    }
    _waiting = AppRoutes.wirdReceived;
    _deliver();
  }

  /// As [open], for a part of a family khatma.
  void openKhatma(KhatmaCodeResult result) {
    _ref.read(receivedKhatmaProvider.notifier).show(result);
    _waiting = AppRoutes.khatmaReceived;
    _deliver();
  }

  bool get _ready => _waiting != null && _ref.read(settingsProvider).onboarded;

  void _deliver() {
    if (!_ready) return;
    // After the frame, because this may be called while the router is moving.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!_ready) return;
        final router = _ref.read(routerProvider);
        final shown = router.routerDelegate.currentConfiguration;
        // The introduction is still on the screen: it leaves by itself.
        if (shown.isNotEmpty &&
            shown.last.matchedLocation == AppRoutes.onboarding) {
          return;
        }
        final preview = _waiting!;
        _waiting = null;
        _ref.read(linkOpenerProvider).makeWay();
        // A preview that is already open shows the new one.
        if (shown.isNotEmpty && shown.last.matchedLocation == preview) {
          return;
        }
        router.push(preview).ignore();
      })
      ..ensureVisualUpdate();
  }
}
