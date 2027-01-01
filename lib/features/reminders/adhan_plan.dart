/// The adhan on Android: which prayers are due with one, and what the phone is
/// told about each. Pure but for the channel; the alarm and the playing are
/// done by Adhan.kt. An iPhone plays a notification sound instead.
library;

import 'package:adhkari/app/labels.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';

/// One this late may still be on its way. Also in Adhan.kt.
const adhanLateness = Duration(minutes: 10);

/// Whether [item] is played by the phone app itself and not as a notification.
bool isAdhan(Planned item) => switch (item.source) {
  final PlannedPrayer prayer => prayer.sound.isAdhan,
  _ => false,
};

/// The ones of [all] that are still to come, or just due.
List<Planned> dueAdhans(List<Planned> all, DateTime now) => [
  for (final item in all)
    if (isAdhan(item) && now.difference(item.at) < adhanLateness) item,
];

/// The words for a choice. While there is one recording there is nothing to
/// tell apart, and it is simply the full adhan.
String soundName(AppLocalizations l10n, PrayerSound sound) => switch (sound) {
  PrayerSound.none => l10n.adhanNone,
  PrayerSound.tone => l10n.adhanTone,
  _ when PrayerSound.recordings.length == 1 => l10n.adhanFull,
  _ => recordingName(l10n, sound),
};

/// Who is heard in a recording.
String recordingName(AppLocalizations l10n, PrayerSound sound) =>
    l10n.localeName == 'ar' ? sound.arabic : sound.english;

Map<String, Object> adhanItem(
  Planned item,
  AppSettings settings,
  AppLocalizations l10n,
) {
  final prayer = item.source as PlannedPrayer;
  return {
    'at': item.at.millisecondsSinceEpoch,
    'title': l10n.prayerNowTitle(l10n.prayerName(prayer.prayer)),
    'body': l10n.prayerAlertBody(
      l10n.timeOf(prayer.time, settings),
      l10n.cityName(settings.prayer!.city),
    ),
    'sound': prayer.sound.file,
    'volume': settings.prayerAlerts.volume / PrayerAlerts.maxVolume,
    'recording': recordingName(l10n, prayer.sound),
    'channel': l10n.adhanTitle,
    'stop': l10n.adhanStop,
  };
}

class AdhanChannel {
  const AdhanChannel();

  static const _channel = MethodChannel('adhkari/adhan');

  /// Replaces everything that was planned.
  Future<void> plan(List<Map<String, Object>> items) async {
    try {
      await _channel.invokeMethod<void>('plan', items);
    } on MissingPluginException {
      // Not on a phone.
    } on PlatformException {
      // Planned again at the next sync.
    }
  }
}
