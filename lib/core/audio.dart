/// One small audio player over a platform channel: Audio.kt on Android and
/// AudioPlugin.swift on an iPhone. One thing plays at a time. The native player
/// is not tied to a screen, so playing on in the background can be added there
/// without changing this side.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where the sound comes from.
@immutable
class AudioSource {
  /// A Flutter asset, by its key in pubspec.yaml.
  const AudioSource.asset(String key) : this._('asset', key);

  /// A recording of the phone app itself, without an extension: res/raw on
  /// Android and the bundle (m4a) on an iPhone.
  const AudioSource.bundled(String name) : this._('bundled', name);

  const AudioSource.file(String path) : this._('file', path);

  /// Only https: the app sends nothing in the clear.
  AudioSource.url(String address) : this._('url', _secure(address));

  const AudioSource._(this.kind, this.value);

  final String kind;
  final String value;

  static String _secure(String address) {
    if (Uri.tryParse(address)?.scheme != 'https') {
      throw ArgumentError.value(address, 'address', 'must be https');
    }
    return address;
  }

  @override
  bool operator ==(Object other) =>
      other is AudioSource && other.kind == kind && other.value == value;

  @override
  int get hashCode => Object.hash(kind, value);
}

enum AudioState { idle, playing, paused, completed, failed }

/// What the controls outside the app show: the notification on Android, the
/// lock screen of an iPhone.
@immutable
class NowPlaying {
  const NowPlaying({
    required this.title,
    required this.subtitle,
    required this.playing,
    this.close = '',
    this.duration,
  });

  final String title;
  final String subtitle;
  final bool playing;

  /// The name of the button that ends it all.
  final String close;

  /// The length to show when the player of the phone cannot tell it. Where it
  /// stands the phone knows by itself.
  final Duration? duration;

  @override
  bool operator ==(Object other) =>
      other is NowPlaying &&
      other.title == title &&
      other.subtitle == subtitle &&
      other.playing == playing &&
      other.close == close &&
      other.duration == duration;

  @override
  int get hashCode => Object.hash(title, subtitle, playing, close, duration);
}

/// What the player is doing, and with which source.
@immutable
class AudioStatus {
  const AudioStatus([this.state = AudioState.idle, this.source]);

  final AudioState state;
  final AudioSource? source;

  bool isPlaying(AudioSource of) => state == AudioState.playing && source == of;

  @override
  bool operator ==(Object other) =>
      other is AudioStatus && other.state == state && other.source == source;

  @override
  int get hashCode => Object.hash(state, source);
}

class AudioPlayerBridge {
  AudioPlayerBridge() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'command') onCommand?.call(call.arguments as String);
      if (call.method == 'seekTo') {
        onSeek?.call(Duration(milliseconds: call.arguments as int));
      }
      if (call.method != 'state') return;
      final values = call.arguments as Map;
      // A word about a source that was replaced meanwhile is old news.
      if (values['token'] != _token) return;
      final state = AudioState.values.asNameMap()[values['state']];
      if (state != null) _set(state);
    });
  }

  static const _channel = MethodChannel('adhkari/audio');

  final _status = ValueNotifier(const AudioStatus());
  int _token = 0;

  /// A button outside the app: play, pause, next, previous or stop.
  void Function(String command)? onCommand;

  /// The bar of the controls outside the app was dragged.
  void Function(Duration to)? onSeek;

  /// Changes when playing starts, pauses, stops, ends or fails.
  ValueListenable<AudioStatus> get status => _status;

  void _set(AudioState state) =>
      _status.value = AudioStatus(state, _status.value.source);

  /// Plays [source] from [from], in place of whatever was playing. [volume] is
  /// a part of the volume of the phone, up to 1.
  Future<void> play(
    AudioSource source, {
    Duration from = Duration.zero,
    double volume = 1,
    double speed = 1,
  }) async {
    final token = ++_token;
    _status.value = AudioStatus(AudioState.playing, source);
    final ok = await _invoke<bool>('play', {
      'token': token,
      'kind': source.kind,
      'value': source.value,
      'position': from.inMilliseconds,
      'volume': volume,
      'speed': speed,
    });
    if (token == _token && ok != true) _set(AudioState.failed);
  }

  Future<void> pause() async {
    if (_status.value.state != AudioState.playing) return;
    _set(AudioState.paused);
    await _invoke<void>('pause');
  }

  Future<void> resume() async {
    if (_status.value.state != AudioState.paused) return;
    _set(AudioState.playing);
    await _invoke<void>('resume');
  }

  /// Both last until the next [play].
  Future<void> setSpeed(double speed) => _invoke<void>('speed', speed);
  Future<void> setVolume(double volume) => _invoke<void>('volume', volume);

  /// Shows the controls outside the app, which also keeps it playing with the
  /// screen off. Null takes them away.
  Future<void> media(NowPlaying? now) => _invoke<void>(
    'media',
    now == null
        ? null
        : {
            'title': now.title,
            'subtitle': now.subtitle,
            'playing': now.playing,
            'close': now.close,
            'duration': now.duration?.inMilliseconds,
          },
  );

  Future<void> seek(Duration to) => _invoke<void>('seek', to.inMilliseconds);

  Future<void> stop() async {
    if (_status.value.state == AudioState.idle) return;
    _token++;
    _status.value = const AudioStatus();
    await _invoke<void>('stop');
  }

  /// Where the sound is now, or null when nothing is loaded.
  Future<Duration?> position() => _time('position');

  Future<Duration?> duration() => _time('duration');

  /// The position every [every], while something plays and someone listens.
  Stream<Duration> positions({
    Duration every = const Duration(milliseconds: 500),
  }) =>
      Stream<void>.periodic(every)
          .where((_) => _status.value.state == AudioState.playing)
          .asyncMap((_) => position())
          .where((at) => at != null)
          .cast<Duration>();

  Future<Duration?> _time(String method) async {
    final ms = await _invoke<int>(method);
    return ms == null || ms < 0 ? null : Duration(milliseconds: ms);
  }

  /// A phone without the player must not crash a screen.
  Future<T?> _invoke<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      debugPrint('Audio, $method: $e');
      return null;
    }
  }
}

final audioProvider = Provider<AudioPlayerBridge>((ref) => AudioPlayerBridge());
