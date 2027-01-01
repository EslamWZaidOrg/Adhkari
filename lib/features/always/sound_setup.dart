/// What the adhan and the spoken dhikr still need on this phone, and what the
/// switches of their page change. Pure, so that it can be tested.
library;

import 'package:adhkari/core/settings.dart';

/// In the order they are asked for.
enum SetupStep { city, notifications, exact, battery, autostart }

/// The makers whose phones stop apps unless told not to.
enum PhoneBrand { xiaomi, oppo, vivo, huawei, samsung }

PhoneBrand? brandOf(String manufacturer) =>
    switch (manufacturer.trim().toLowerCase()) {
      'xiaomi' || 'redmi' || 'poco' => PhoneBrand.xiaomi,
      'oppo' || 'realme' || 'oneplus' => PhoneBrand.oppo,
      'vivo' || 'iqoo' => PhoneBrand.vivo,
      'huawei' || 'honor' => PhoneBrand.huawei,
      'samsung' => PhoneBrand.samsung,
      _ => null,
    };

/// The steps that are shown for this phone and these switches, done or not.
List<SetupStep> setupSteps({
  required bool adhan,
  required bool voice,
  required bool ios,
  required PhoneBrand? brand,
}) => [
  if (adhan || voice) ...[
    if (adhan) SetupStep.city,
    SetupStep.notifications,
    if (!ios) ...[
      SetupStep.exact,
      SetupStep.battery,
      if (brand != null) SetupStep.autostart,
    ],
  ],
];

/// Those of [steps] that are still to be done. What cannot be told counts as
/// done, so that nothing is asked for in vain.
List<SetupStep> missingSteps(
  List<SetupStep> steps, {
  required AppSettings settings,
  required bool? allowed,
  required bool? exact,
  required bool? batteryFree,
}) => [
  for (final step in steps)
    if (!switch (step) {
      SetupStep.city => settings.prayer != null,
      SetupStep.notifications => allowed ?? true,
      SetupStep.exact => exact ?? true,
      SetupStep.battery => batteryFree ?? true,
      SetupStep.autostart => settings.autostartSeen,
    })
      step,
];

/// The switch of the adhan as the page first shows it. Off for who has prayer
/// times and said no: switched the alerts off, took the one at the time of the
/// prayer away, or chose another sound.
bool offersAdhan(AppSettings settings) {
  final alerts = settings.prayerAlerts;
  if (alerts.adhanOn) return true;
  if (alerts.sounds.isNotEmpty) return false;
  return alerts.enabled ? alerts.atTime : settings.prayer == null;
}

/// [settings] as the switches of the page say. Who has the adhan already keeps
/// their sounds, and their prayers stay chosen.
AppSettings withSounds(
  AppSettings settings, {
  required bool adhan,
  required bool voice,
}) {
  final alerts = settings.prayerAlerts;
  final next = switch ((adhan, alerts.adhanOn)) {
    (true, false) when alerts.enabled => alerts.copyWith(
      atTime: true,
      sounds: {
        for (final prayer in PrayerAlerts.allPrayers)
          prayer: PrayerSound.recordings.first,
      },
    ),
    (true, false) => alerts.withAdhan(true),
    (false, true) => alerts.withAdhan(false),
    _ => alerts,
  };
  return settings.copyWith(
    prayerAlerts: next,
    voice: settings.voice.copyWith(enabled: voice),
    soundSetup: SoundSetup.on,
  );
}

/// What became of the last adhan that did not simply sound.
enum AdhanTrouble {
  /// The phone was off.
  off,

  /// The app was stopped from the settings or by the phone.
  stopped,
  exact,
  battery,
  notifications,

  /// Its channel is switched off in the settings of the system.
  blocked,
  failed,
  unknown,
}

/// A record of Adhan.kt as a trouble to tell of. Null when it sounded, or when
/// the user's own silence or a call held it back, or after two days.
AdhanTrouble? troubleOf(String? result, DateTime? at, DateTime now) {
  if (result == null || at == null) return null;
  if (now.difference(at) > const Duration(days: 2)) return null;
  return switch (result) {
    'played' || 'call' || 'silentPhone' || 'dnd' => null,
    _ => AdhanTrouble.values.asNameMap()[result] ?? AdhanTrouble.unknown,
  };
}
