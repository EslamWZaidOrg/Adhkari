/// What Android is told: the settings of the spoken dhikr and its phrases, and
/// the spoken prayer alerts that are due. Pure.
library;

import 'package:adhkari/app/labels.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/voice/voice_plan.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';

/// One this late may still be on its way. Also in Voice.kt.
const voiceLateness = Duration(minutes: 10);

/// How far ahead Android knows when the prayers begin, to keep quiet then.
const _quietDays = nativePrayerDays;

/// Whether [item] is said by the app itself on Android.
bool isSpoken(Planned item) => switch (item.source) {
  final PlannedPrayer prayer => prayer.sound == PrayerSound.voice,
  _ => false,
};

Map<String, Object> voicePhraseItem(Dhikr dhikr, AppLocalizations l10n) => {
  'id': dhikr.id,
  'key': voiceKey(dhikr.id),
  'title': l10n.voiceNotifyTitle,
  'text': dhikr.text,
};

Map<String, Object> voiceConfig({
  required List<Planned> all,
  required DateTime now,
  required AppSettings settings,
  required ContentLibrary content,
  required AppLocalizations l10n,
}) {
  final voice = settings.voice;
  final phrases = chosenPhrases(content, voice);
  return {
    // Not before the first screens were read: it is on from the start.
    'enabled':
        voice.enabled &&
        settings.onboarded &&
        !settings.muted &&
        phrases.isNotEmpty,
    'speak': voice.speak,
    'every': voice.every,
    'from': voice.from,
    'to': voice.to,
    'volume': voice.volume / 100,
    'channel': l10n.voiceChannel,
    'prayerChannel': l10n.voicePrayerChannel,
    'phrases': [for (final dhikr in phrases) voicePhraseItem(dhikr, l10n)],
    'quiet': [
      for (final at in prayerStarts(settings, now, _quietDays))
        at.millisecondsSinceEpoch,
    ],
    'prayers': [
      for (final item in all)
        if (isSpoken(item) && now.difference(item.at) < voiceLateness)
          _prayerItem(item, settings, l10n),
    ],
  };
}

Map<String, Object> _prayerItem(
  Planned item,
  AppSettings settings,
  AppLocalizations l10n,
) {
  final prayer = item.source as PlannedPrayer;
  final name = l10n.prayerName(prayer.prayer);
  final spoken = spokenPrayer(prayer);
  // As the notification of a tone: the one before goes when the time comes.
  final before = prayer.time.difference(prayer.at);
  final kept = !prayer.early
      ? const Duration(minutes: 45)
      : settings.prayerAlerts.heardAt(prayer.prayer) != PrayerSound.none
      ? before
      : before + const Duration(minutes: 15);
  return {
    'at': item.at.millisecondsSinceEpoch,
    'title': prayer.early
        ? l10n.prayerSoonTitle(name)
        : l10n.prayerNowTitle(name),
    'body': l10n.prayerAlertBody(
      l10n.timeOf(prayer.time, settings),
      l10n.cityName(settings.prayer!.city),
    ),
    'shown': kept.inMilliseconds,
    'key': spoken.key,
    'text': spoken.text,
    'volume': settings.prayerAlerts.volume / PrayerAlerts.maxVolume,
  };
}
