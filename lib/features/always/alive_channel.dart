/// What Android knows about keeping the adhan and the spoken dhikr alive. The
/// other side is KeepAlive.kt.
library;

import 'package:adhkari/core/host.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final aliveChannelProvider = Provider<AliveChannel>(
  (ref) => const AliveChannel(),
);

/// A moment and what came of it.
typedef SoundRecord = ({DateTime at, String result});

typedef AliveState = ({
  String manufacturer,
  SoundRecord? adhan,
  SoundRecord? voice,
});

class AliveChannel {
  const AliveChannel();

  static const _channel = MethodChannel('adhkari/alive');

  Future<T?> _call<T>(String method) async {
    if (isIOS) return null;
    try {
      return await _channel.invokeMethod<T>(method);
    } on MissingPluginException {
      // Not on a phone.
    } on PlatformException catch (e) {
      debugPrint('Alive, $method: $e');
    }
    return null;
  }

  static SoundRecord? _record(Object? at, Object? result) =>
      at is int && result is String
      ? (at: DateTime.fromMillisecondsSinceEpoch(at), result: result)
      : null;

  Future<AliveState?> state() async {
    final map = await _call<Map<Object?, Object?>>('state');
    if (map == null) return null;
    return (
      manufacturer: map['manufacturer'] as String? ?? '',
      adhan: _record(map['adhanAt'], map['adhanResult']),
      voice: _record(map['voiceAt'], map['voiceResult']),
    );
  }

  /// The maker's own page, or the page of the app when there is none.
  Future<bool> openAutostart() async =>
      await _call<bool>('openAutostart') ?? false;

  /// The trouble with the last adhan was read.
  Future<void> dismiss() => _call('dismiss');
}
