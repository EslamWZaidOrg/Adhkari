/// The phone's side of the spoken dhikr and prayer time: Voice.kt on Android,
/// VoicePlugin.swift on an iPhone. The sound of a phrase is a bundled recording
/// of a person when there is one, else the phone's own Arabic voice, rendered
/// once to a file. No text leaves the phone.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final voiceChannelProvider = Provider<VoiceChannel>(
  (ref) => const VoiceChannel(),
);

/// A phrase by the name of its file, and what the voice of the phone says.
typedef VoicePhrase = ({String key, String text});

class VoiceChannel {
  const VoiceChannel();

  static const _channel = MethodChannel('adhkari/voice');

  Future<T?> _call<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      // Not on a phone.
    } on PlatformException catch (e) {
      debugPrint('Voice, $method: $e');
    }
    return null;
  }

  static Map<String, String> _map(VoicePhrase phrase) => {
    'key': phrase.key,
    'text': phrase.text,
  };

  /// Whether the phone has an Arabic voice of its own. Null when not known.
  Future<bool?> hasArabicVoice() async =>
      (await _call<Map<Object?, Object?>>('state'))?['arabic'] as bool?;

  /// Replaces what Android has planned.
  Future<void> plan(Map<String, Object> config) => _call('plan', config);

  /// Renders what is missing on an iPhone and names the sound file of each
  /// phrase that has one.
  Future<Map<String, String>> prepare(List<VoicePhrase> phrases) async {
    final files = await _call<Map<Object?, Object?>>('prepare', {
      'items': [for (final phrase in phrases) _map(phrase)],
    });
    return {
      for (final MapEntry(:key, :value) in (files ?? const {}).entries)
        if (key is String && value is String) key: value,
    };
  }

  /// Plays one phrase now, whatever the ringer says: it was asked for. False
  /// when there is no voice for it.
  Future<bool> preview(VoicePhrase phrase, {required double volume}) async =>
      await _call<bool>('preview', {..._map(phrase), 'volume': volume}) ??
      false;

  Future<void> stopPreview() => _call('stopPreview');

  /// Told when a preview ends by itself.
  void onPreviewDone(VoidCallback? done) => _channel.setMethodCallHandler(
    done == null
        ? null
        : (call) async {
            if (call.method == 'previewDone') done();
          },
  );

  /// Shows and says one as a planned one would, on Android: "ok", "quiet" on a
  /// phone that may not make a sound now, "noVoice" or "blocked".
  Future<String> tryNow(Map<String, Object> item) async =>
      await _call<String>('tryNow', item) ?? 'blocked';

  /// The system page that adds voices. Android only.
  Future<void> openVoiceInstall() => _call('install');
}
