import 'package:flutter/foundation.dart' show immutable, setEquals;

/// The short dhikr that is spoken through the day. Off until the user turns it
/// on.
@immutable
class VoiceSettings {
  const VoiceSettings({
    this.enabled = false,
    this.every = defaultEvery,
    this.from = 9 * 60,
    this.to = 21 * 60,
    this.off = const {},
    this.speak = true,
    this.volume = maxVolume,
  });

  /// Damaged values fall back to the defaults.
  factory VoiceSettings.fromJson(Object? json) {
    const defaults = VoiceSettings();
    if (json is! Map<String, dynamic>) return defaults;
    bool flag(String key, bool fallback) => switch (json[key]) {
      final bool value => value,
      _ => fallback,
    };
    int minute(String key, int fallback) => switch (json[key]) {
      final int m when m >= 0 && m < 24 * 60 => m,
      _ => fallback,
    };
    final from = minute('from', defaults.from);
    final to = minute('to', defaults.to);
    final off = json['off'];
    return VoiceSettings(
      enabled: flag('enabled', defaults.enabled),
      every: switch (json['every']) {
        final int n when everyChoices.contains(n) => n,
        _ => defaults.every,
      },
      from: from < to ? from : defaults.from,
      to: from < to ? to : defaults.to,
      off: off is List ? {...off.whereType<String>()} : defaults.off,
      speak: flag('speak', defaults.speak),
      volume: switch (json['volume']) {
        final int v when v >= minVolume && v <= maxVolume => v,
        _ => defaults.volume,
      },
    );
  }

  /// Minutes between two.
  static const everyChoices = [5, 10, 15, 30, 60, 120, 180];
  static const defaultEvery = 60;
  static const minVolume = 20;
  static const maxVolume = 100;

  final bool enabled;
  final int every;

  /// The hours of the day, in minutes after midnight, both included.
  final int from;
  final int to;

  /// The ids of the phrases that are unticked, so that a new one starts ticked.
  final Set<String> off;

  /// Spoken, or only shown.
  final bool speak;

  /// Percent of the volume of notifications. Android only.
  final int volume;

  VoiceSettings copyWith({
    bool? enabled,
    int? every,
    int? from,
    int? to,
    Set<String>? off,
    bool? speak,
    int? volume,
  }) => VoiceSettings(
    enabled: enabled ?? this.enabled,
    every: every ?? this.every,
    from: from ?? this.from,
    to: to ?? this.to,
    off: off ?? this.off,
    speak: speak ?? this.speak,
    volume: volume ?? this.volume,
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'every': every,
    'from': from,
    'to': to,
    'off': [...off],
    'speak': speak,
    'volume': volume,
  };

  @override
  bool operator ==(Object other) =>
      other is VoiceSettings &&
      other.enabled == enabled &&
      other.every == every &&
      other.from == from &&
      other.to == to &&
      setEquals(other.off, off) &&
      other.speak == speak &&
      other.volume == volume;

  @override
  int get hashCode =>
      Object.hash(enabled, every, from, to, off.length, speak, volume);
}
