/// The adhan on Android: which prayers are due with one, and what the phone is
/// told about each. Pure but for the channel; the alarm and the playing are
/// done by Adhan.kt. An iPhone plays a notification sound instead.
library;

import 'package:adhkari/app/labels.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/foundation.dart';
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
  PrayerSound.voice => l10n.voicePrayerSound,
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
    'alarm': settings.prayerAlerts.overSilent,
  };
}

/// What the button to try the adhan sends: as a real one, with its own words.
/// The moment is set by the phone.
Map<String, Object> adhanTestItem(AppSettings settings, AppLocalizations l10n) {
  final sound = PrayerSound.recordings.first;
  return {
    'title': l10n.adhanTestTitle,
    'body': l10n.adhanTestBody,
    'sound': sound.file,
    'volume': settings.prayerAlerts.volume / PrayerAlerts.maxVolume,
    'recording': recordingName(l10n, sound),
    'channel': l10n.adhanTitle,
    'stop': l10n.adhanStop,
    'alarm': settings.prayerAlerts.overSilent,
  };
}

/// What of the phone can keep an adhan from being heard.
typedef AdhanPhone = ({int alarmVolume, bool silent, bool blocked});

class AdhanChannel {
  const AdhanChannel();

  static const _channel = MethodChannel('adhkari/adhan');

  Future<T?> _call<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      // Not on a phone.
    } on PlatformException catch (e) {
      debugPrint('Adhan, $method: $e');
    }
    return null;
  }

  /// Replaces everything that was planned. A failure is put right at the next
  /// sync.
  Future<void> plan(List<Map<String, Object>> items) => _call('plan', items);

  /// Sets a real alarm some seconds ahead. False when it could not be exact.
  Future<bool> test(Map<String, Object> item) async =>
      await _call<bool>('test', item) ?? false;

  /// Plays as the adhan will sound. False when it could not.
  Future<bool> preview(
    PrayerSound sound, {
    required double volume,
    required bool alarm,
  }) async =>
      await _call<bool>('preview', {
        'sound': sound.file,
        'volume': volume,
        'alarm': alarm,
      }) ??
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

  Future<AdhanPhone?> phone() async {
    final state = await _call<Map<Object?, Object?>>('state');
    if (state == null) return null;
    return (
      alarmVolume: state['alarmVolume'] as int? ?? 1,
      silent: state['silent'] == true,
      blocked: state['blocked'] == true,
    );
  }

  /// Turns the volume of alarms most of the way up.
  Future<void> raiseVolume() => _call('raiseVolume');
}
