import 'dart:convert';
import 'dart:io';

import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/voice_settings.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/voice/voice_config.dart';
import 'package:adhkari/features/reminders/voice/voice_plan.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;

import '../support/app.dart';

const on = VoiceSettings(enabled: true);

void main() {
  final now = DateTime(2027, 3, 10, 8);
  final l10n = lookupAppLocalizations(const Locale('ar'));

  List<Planned> plan(AppSettings settings, {DateTime? at, int limit = 64}) =>
      planVoice(
        now: at ?? now,
        settings: settings,
        content: devContent,
        limit: limit,
      );

  String idOf(Planned item) => (item.source as VoiceDue).dhikr.id;

  test('each phrase is an approved, short record with a source', () {
    final records = {
      for (final r
          in (jsonDecode(File('content/adhkar.json').readAsStringSync())
                  as Map)['adhkar']
              as List)
        (r as Map)['id'] as String: r,
    };
    for (final id in voicePhraseIds) {
      final record = records[id];
      expect(record, isNotNull, reason: id);
      expect(record!['review_status'], 'approved', reason: id);
      expect(record['source_text'], isNotEmpty, reason: id);
      expect((record['text'] as String).length, lessThan(60), reason: id);
    }
    expect(voicePhrases(devContent), hasLength(voicePhraseIds.length));
  });

  test('off at first, and once an hour from 9 to 21', () {
    expect(const AppSettings().voice.enabled, isFalse);
    expect(plan(const AppSettings()), isEmpty);
    expect(voiceMinutes(on), [for (var h = 9; h <= 21; h++) h * 60]);
  });

  test('comes at the pace inside the hours, phrase after phrase', () {
    final items = plan(const AppSettings(onboarded: true, voice: on));
    expect(items.first.at, DateTime(2027, 3, 10, 9));
    expect(items[1].at, DateTime(2027, 3, 10, 10));
    // After the last hour of the day, the first of the next.
    expect(items[12].at, DateTime(2027, 3, 10, 21));
    expect(items[13].at, DateTime(2027, 3, 11, 9));
    final phrases = voicePhraseIds.length;
    expect(idOf(items[phrases]), idOf(items[0]));
    expect(idOf(items[1]), isNot(idOf(items[0])));
    expect(items.map((i) => i.id).toSet(), hasLength(items.length));
    expect(items.every((i) => isPlannedId(i.id) && i.id >= 2100), isTrue);
  });

  test('a later plan keeps the id and the phrase of a time', () {
    const settings = AppSettings(onboarded: true, voice: on);
    final before = plan(settings);
    final after = plan(settings, at: DateTime(2027, 3, 11, 12, 30));
    final same = before.firstWhere((i) => i.at == after.first.at);
    expect(same.id, after.first.id);
    expect(idOf(same), idOf(after.first));
  });

  test('only the ticked phrases, and nothing when muted', () {
    final one = on.copyWith(off: {...voicePhraseIds.skip(1)});
    expect(plan(AppSettings(onboarded: true, voice: one)).map(idOf).toSet(), {
      voicePhraseIds.first,
    });
    expect(
      plan(const AppSettings(onboarded: true, voice: on, muted: true)),
      isEmpty,
    );
  });

  test('nothing in the ten minutes after a prayer time begins', () {
    final settings = AppSettings(
      onboarded: true,
      prayer: cairo,
      voice: on.copyWith(every: 5),
    );
    final dhuhr = cairo.timesOn(now)[PrayerTime.dhuhr]!;
    final items = plan(settings, at: dhuhr.subtract(const Duration(hours: 1)));
    expect(
      items.where(
        (i) =>
            !i.at.isBefore(dhuhr) && i.at.difference(dhuhr) < voicePrayerQuiet,
      ),
      isEmpty,
    );
    expect(items.any((i) => i.at.isAfter(dhuhr)), isTrue);
  });

  test('the wall clock holds over a change of daylight saving', () {
    // Egypt changes its clocks on the last Friday of April.
    final items = plan(
      const AppSettings(onboarded: true, voice: on),
      at: DateTime(2027, 4, 29, 8),
    );
    expect(items.every((i) => i.at.minute == 0 && i.at.hour >= 9), isTrue);
  });

  group('on an iPhone', () {
    final settings = AppSettings(
      onboarded: true,
      prayer: cairo,
      prayerAlerts: const PrayerAlerts(enabled: true),
      nudges: const NudgeSettings(enabled: true, perDay: 8),
      voice: on.copyWith(every: 5),
    );
    List<Planned> all() {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final result = upcoming(
        planAll(
          now: now,
          settings: settings,
          content: devContent,
          facts: const ReminderFacts(),
        ),
        now,
      );
      debugDefaultTargetPlatformOverride = null;
      return result;
    }

    test('the dhikr is part of the plan, and of it alone there', () {
      expect(all().any((i) => i.source is VoiceDue), isTrue);
      final android = planAll(
        now: now,
        settings: settings,
        content: devContent,
        facts: const ReminderFacts(),
      );
      expect(android.any((i) => i.source is VoiceDue), isFalse);
    });

    test('it takes no place of the others of the next two days', () {
      final plan = all();
      final shared = soonest(plan, iosPlanLimit);
      expect(shared, hasLength(iosPlanLimit));
      final until = plan.first.at.add(const Duration(days: 2));
      final near = [
        for (final i in plan)
          if (i.source is! VoiceDue && i.at.isBefore(until)) i,
      ];
      expect(shared, containsAll(near.take(iosPlanLimit)));
      final said = shared.where((i) => i.source is VoiceDue).length;
      expect(said, greaterThan(0));
      expect(said, lessThanOrEqualTo(iosPlanLimit ~/ 3));
      for (var i = 1; i < shared.length; i++) {
        expect(shared[i].at.isBefore(shared[i - 1].at), isFalse);
      }
    });

    test('alone it has the whole of the limit', () {
      expect(soonest(plan(settings), iosPlanLimit), hasLength(iosPlanLimit));
    });
  });

  group('the spoken prayer time', () {
    final alerts = const PrayerAlerts(enabled: true, before: 10)
        .withSound(PrayerTime.asr, PrayerSound.voice)
        .copyWith(spokenEarly: {PrayerTime.asr});
    final settings = AppSettings(
      onboarded: true,
      prayer: cairo,
      prayerAlerts: alerts,
    );

    test('is a choice for the time and for the alert before it', () {
      final spoken = [
        for (final p in allPrayerAlerts(now, settings))
          if (p.sound == PrayerSound.voice) p,
      ];
      expect(spoken.every((p) => p.prayer == PrayerTime.asr), isTrue);
      expect(spoken.where((p) => p.early), isNotEmpty);
      expect(spoken.where((p) => !p.early), isNotEmpty);
      final early = spokenPrayer(spoken.firstWhere((p) => p.early));
      expect(early.key, 'prayer_soon_asr_10');
      expect(early.text, l10n.voicePrayerSoon(10, '10', l10n.prayerAsr));
    });

    test('is kept with the settings', () {
      final again = AppSettings.fromJson(
        jsonDecode(jsonEncode(settings.toJson())) as Map<String, dynamic>,
      );
      expect(again.prayerAlerts.spokenEarly, {PrayerTime.asr});
      expect(again.prayerAlerts.soundOf(PrayerTime.asr), PrayerSound.voice);
      expect(again.prayerAlerts.adhanOn, isFalse);
    });

    test('goes to Android with its words, and no dhikr while muted', () {
      final all = planAll(
        now: now,
        settings: settings,
        content: devContent,
        facts: const ReminderFacts(),
      );
      final config = voiceConfig(
        all: all,
        now: now,
        settings: settings.copyWith(voice: on),
        content: devContent,
        l10n: l10n,
      );
      expect(config['enabled'], isTrue);
      expect(config['phrases'], hasLength(voicePhraseIds.length));
      expect(config['quiet'], isNotEmpty);
      final due = all.where(
        (i) => isSpoken(i) && now.difference(i.at) < voiceLateness,
      );
      expect(config['prayers'], hasLength(due.length));
      expect(
        voiceConfig(
          all: const [],
          now: now,
          settings: settings.copyWith(voice: on, muted: true),
          content: devContent,
          l10n: l10n,
        )['enabled'],
        isFalse,
      );
    });
  });

  test('damaged settings fall back to the defaults', () {
    expect(
      VoiceSettings.fromJson(const {'every': 7, 'from': 900, 'to': 100}),
      const VoiceSettings(),
    );
  });
}
