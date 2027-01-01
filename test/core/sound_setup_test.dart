import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/always/sound_setup.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

void main() {
  test('a new install has the adhan and the spoken dhikr on', () async {
    final db = memoryDatabase();
    addTearDown(db.close);
    final s = await AppSettings.load(db);
    expect(s.prayerAlerts.adhanOn, isTrue);
    for (final prayer in PrayerAlerts.allPrayers) {
      expect(s.prayerAlerts.heardAt(prayer).isAdhan, isTrue);
    }
    expect(s.voice.enabled, isTrue);
    expect(s.voice.every, 60);
    expect(s.soundSetup, SoundSetup.on);
  });

  test('who updated is asked first, who stopped everything is not', () {
    final old = const AppSettings(onboarded: true).toJson()
      ..remove('soundSetup');
    expect(AppSettings.fromJson(old).soundSetup, SoundSetup.ask);
    expect(AppSettings.fromJson(old).voice.enabled, isFalse);
    expect(
      AppSettings.fromJson({...old, 'muted': true}).soundSetup,
      SoundSetup.on,
    );
  });

  test('the adhan switch starts off for who said no to alerts', () {
    expect(offersAdhan(const AppSettings()), isTrue);
    expect(offersAdhan(AppSettings(prayer: cairo)), isFalse);
    expect(
      offersAdhan(
        AppSettings(
          prayer: cairo,
          prayerAlerts: const PrayerAlerts(enabled: true),
        ),
      ),
      isTrue,
    );
    expect(
      offersAdhan(
        const AppSettings(
          prayerAlerts: PrayerAlerts(enabled: true, atTime: false),
        ),
      ),
      isFalse,
    );
  });

  test('turning on keeps the chosen prayers', () {
    final s = withSounds(
      const AppSettings(
        prayerAlerts: PrayerAlerts(enabled: true, prayers: {PrayerTime.fajr}),
      ),
      adhan: true,
      voice: true,
    );
    expect(s.prayerAlerts.prayers, {PrayerTime.fajr});
    expect(s.prayerAlerts.adhanOn, isTrue);
    expect(s.voice.enabled, isTrue);
    expect(s.soundSetup, SoundSetup.on);
    final off = withSounds(s, adhan: false, voice: false);
    expect(off.prayerAlerts.adhanOn, isFalse);
    expect(off.voice.enabled, isFalse);
  });

  test('the steps of each phone, and which are left', () {
    expect(setupSteps(adhan: true, voice: true, ios: true, brand: null), [
      SetupStep.city,
      SetupStep.notifications,
    ]);
    expect(
      setupSteps(
        adhan: false,
        voice: false,
        ios: false,
        brand: PhoneBrand.xiaomi,
      ),
      isEmpty,
    );
    final steps = setupSteps(
      adhan: true,
      voice: false,
      ios: false,
      brand: brandOf('Xiaomi'),
    );
    expect(steps, SetupStep.values);
    expect(
      missingSteps(
        steps,
        settings: AppSettings(prayer: cairo),
        allowed: true,
        exact: false,
        batteryFree: null,
      ),
      [SetupStep.exact, SetupStep.autostart],
    );
  });

  test('only a trouble of the last two days is told', () {
    final now = DateTime(2026, 3, 10, 12);
    final at = DateTime(2026, 3, 10, 5);
    expect(troubleOf('played', at, now), isNull);
    expect(troubleOf('silentPhone', at, now), isNull);
    expect(troubleOf('stopped', at, now), AdhanTrouble.stopped);
    expect(troubleOf('stopped', DateTime(2026, 3, 7), now), isNull);
    expect(troubleOf(null, at, now), isNull);
  });
}
