/// When the spoken dhikr comes and which phrase it is, and the words of the
/// spoken prayer time. Pure, so that it can be tested. Voice.kt repeats the
/// rules of the times and of the order: change both together.
library;

import 'package:adhkari/app/labels.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/voice_settings.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';

/// The approved short records that can be spoken, and the only list of them:
/// tasbih, tahmid, tahlil, takbir, istighfar, tasbih with praise, hawqala.
const voicePhraseIds = [
  'hadith-10948-1',
  'hadith-3567-2',
  'hadith-3567',
  'hadith-10948-3',
  'hadith-10947-1',
  'hadith-5516',
  'hadith-65086',
];

/// Ids from 2100 to 2199, on an iPhone. Android has an alarm of its own.
const voiceIdBase = 2100;
const _voiceIds = 100;

/// Nothing is said for so long after a prayer time begins.
const voicePrayerQuiet = Duration(minutes: 10);

/// The records of [voicePhraseIds] that the content has.
List<Dhikr> voicePhrases(ContentLibrary content) => [
  for (final id in voicePhraseIds) ?content.byId(id),
];

/// Those that are ticked.
List<Dhikr> chosenPhrases(ContentLibrary content, VoiceSettings voice) => [
  for (final dhikr in voicePhrases(content))
    if (!voice.off.contains(dhikr.id)) dhikr,
];

/// The minutes of the day at which one comes.
List<int> voiceMinutes(VoiceSettings voice) => [
  for (var m = voice.from; m <= voice.to; m += voice.every) m,
];

/// When the prayers begin, from yesterday on. None without a city.
List<DateTime> prayerStarts(AppSettings settings, DateTime now, int days) {
  final city = settings.prayer;
  if (city == null) return const [];
  return [
    for (var i = -1; i <= days; i++)
      for (final MapEntry(key: prayer, value: time)
          in city.timesOn(DateTime(now.year, now.month, now.day + i)).entries)
        if (PrayerAlerts.allPrayers.contains(prayer)) time,
  ];
}

bool _afterPrayerTime(DateTime at, List<DateTime> starts) => starts.any(
  (start) => !at.isBefore(start) && at.difference(start) < voicePrayerQuiet,
);

/// One spoken dhikr of an iPhone.
class VoiceDue {
  const VoiceDue(this.dhikr);

  final Dhikr dhikr;
}

/// The ones to come, soonest first, [limit] at most.
List<Planned> planVoice({
  required DateTime now,
  required AppSettings settings,
  required ContentLibrary content,
  int days = extraDays,
  int limit = iosPendingLimit,
}) {
  final voice = settings.voice;
  final phrases = chosenPhrases(content, voice);
  if (!settings.onboarded ||
      settings.muted ||
      !voice.enabled ||
      phrases.isEmpty) {
    return const [];
  }
  final minutes = voiceMinutes(voice);
  final starts = prayerStarts(settings, now, days);
  final plan = <Planned>[];
  for (var i = 0; i < days && plan.length < limit; i++) {
    final date = DateTime(now.year, now.month, now.day + i);
    final day = daysBetween('2000-01-01', dayKey(date));
    for (final (slot, minute) in minutes.indexed) {
      // Built from calendar fields, so the wall-clock time survives DST.
      final at = DateTime(
        date.year,
        date.month,
        date.day,
        minute ~/ 60,
        minute % 60,
      );
      if (!at.isAfter(now) || _afterPrayerTime(at, starts)) continue;
      // Of the place in the endless row of times, so that a new plan keeps both
      // the id and the phrase.
      final number = day * minutes.length + slot;
      plan.add(
        Planned(
          voiceIdBase + number % _voiceIds,
          at,
          VoiceDue(phrases[number % phrases.length]),
        ),
      );
      if (plan.length == limit) break;
    }
  }
  return plan;
}

/// The name of the recording of a phrase, and of the file rendered for it.
String voiceKey(String id) => id.replaceAll('-', '_');

/// What is said with a prayer alert: interface words, always in Arabic, which
/// is the language of the voice.
({String key, String text}) spokenPrayer(PlannedPrayer prayer) {
  final l10n = lookupAppLocalizations(AppLanguage.arabic.locale);
  final name = l10n.prayerName(prayer.prayer);
  if (!prayer.early) {
    return (
      key: 'prayer_now_${prayer.prayer.name}',
      text: l10n.voicePrayerNow(name),
    );
  }
  final minutes = prayer.time.difference(prayer.at).inMinutes;
  return (
    key: 'prayer_soon_${prayer.prayer.name}_$minutes',
    text: l10n.voicePrayerSoon(minutes, '$minutes', name),
  );
}
