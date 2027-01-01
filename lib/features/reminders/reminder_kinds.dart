/// The kinds of notifications, each with its own switch, and the three ready
/// choices of how many of them. Pure, so that it can be tested.
library;

import 'package:adhkari/core/host.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/share_today/share_pick.dart';

enum ReminderKind {
  morning,
  evening,
  sleep,
  prayerBefore,
  prayerAt,
  afterPrayer,
  myWird,
  memorize,
  note,
  dhikr,
  dailyPicture,
  weeklyPictures,
  libraryNews,
  friday;

  static ReminderKind of(WirdKind wird) => switch (wird) {
    WirdKind.morning => morning,
    WirdKind.evening => evening,
    _ => sleep,
  };

  WirdKind? get wird => switch (this) {
    morning => WirdKind.morning,
    evening => WirdKind.evening,
    sleep => WirdKind.sleep,
    _ => null,
  };
}

/// The kinds that [content] has something to say for.
Set<ReminderKind> availableKinds(ContentLibrary content) {
  final pictures = dailySharePool(content).isNotEmpty;
  return {
    for (final kind in ReminderKind.values)
      if (switch (kind) {
        ReminderKind.morning ||
        ReminderKind.evening ||
        ReminderKind.sleep => content.has(kind.wird!),
        ReminderKind.afterPrayer => content.has(WirdKind.afterPrayer),
        ReminderKind.dailyPicture || ReminderKind.weeklyPictures => pictures,
        // Needs work in the background, which the iPhone app does not do.
        ReminderKind.libraryNews => !isIOS,
        _ => true,
      })
        kind,
  };
}

/// Whether [kind] is switched on. The kinds that need a city are on even
/// before one is chosen: they start to arrive once it is.
bool isKindOn(AppSettings s, ReminderKind kind) => switch (kind) {
  ReminderKind.morning ||
  ReminderKind.evening ||
  ReminderKind.sleep => s.reminders[kind.wird]!.enabled,
  ReminderKind.prayerBefore => s.prayerAlerts.earlyOn,
  ReminderKind.prayerAt => s.prayerAlerts.atTimeOn,
  ReminderKind.afterPrayer => s.afterPrayer.enabled,
  ReminderKind.myWird => s.myWirdReminder.enabled,
  ReminderKind.memorize => s.memorizeReminder.enabled,
  ReminderKind.note => s.message.enabled,
  ReminderKind.dhikr => s.nudges.enabled,
  ReminderKind.dailyPicture => s.pictures.daily,
  ReminderKind.weeklyPictures => s.pictures.thursday || s.pictures.friday,
  ReminderKind.libraryNews => s.libraryNews,
  ReminderKind.friday => s.nudges.friday,
};

/// [s] with [kind] switched, and every chosen time kept.
AppSettings withKind(AppSettings s, ReminderKind kind, bool on) =>
    switch (kind) {
      ReminderKind.morning ||
      ReminderKind.evening ||
      ReminderKind.sleep => s.copyWith(
        reminders: {
          ...s.reminders,
          kind.wird!: s.reminders[kind.wird]!.copyWith(enabled: on),
        },
      ),
      ReminderKind.prayerBefore => s.copyWith(
        prayerAlerts: s.prayerAlerts.withAlerts(early: on),
      ),
      ReminderKind.prayerAt => s.copyWith(
        prayerAlerts: s.prayerAlerts.withAlerts(atTime: on),
      ),
      ReminderKind.afterPrayer => s.copyWith(
        afterPrayer: s.afterPrayer.copyWith(enabled: on),
      ),
      ReminderKind.myWird => s.copyWith(
        myWirdReminder: s.myWirdReminder.copyWith(enabled: on),
      ),
      ReminderKind.memorize => s.copyWith(
        memorizeReminder: s.memorizeReminder.copyWith(enabled: on),
      ),
      ReminderKind.note => s.copyWith(message: s.message.copyWith(enabled: on)),
      ReminderKind.dhikr => s.copyWith(nudges: s.nudges.copyWith(enabled: on)),
      ReminderKind.dailyPicture => s.copyWith(
        pictures: s.pictures.withSlot(null, on: on),
      ),
      ReminderKind.weeklyPictures => s.copyWith(
        pictures: s.pictures
            .withSlot(ShareSlot.thursday, on: on)
            .withSlot(ShareSlot.friday, on: on),
      ),
      ReminderKind.libraryNews => s.copyWith(libraryNews: on),
      ReminderKind.friday => s.copyWith(nudges: s.nudges.copyWith(friday: on)),
    };

/// How many notifications, chosen with one tap.
enum ReminderPreset {
  few({
    ReminderKind.morning,
    ReminderKind.evening,
    ReminderKind.prayerAt,
    ReminderKind.libraryNews,
  }, 1),
  medium({
    ReminderKind.morning,
    ReminderKind.evening,
    ReminderKind.sleep,
    ReminderKind.prayerBefore,
    ReminderKind.prayerAt,
    ReminderKind.afterPrayer,
    ReminderKind.myWird,
    ReminderKind.memorize,
    ReminderKind.note,
    ReminderKind.dhikr,
    ReminderKind.weeklyPictures,
    ReminderKind.libraryNews,
    ReminderKind.friday,
  }, 2),

  /// Everything. Accepting the offer chooses this.
  many({...ReminderKind.values}, NudgeSettings.defaultPerDay);

  const ReminderPreset(this.kinds, this.dhikrPerDay);

  final Set<ReminderKind> kinds;
  final int dhikrPerDay;
}

/// [s] with exactly [on] of the kinds [content] has, and the number of dhikr a
/// day of [dhikrPerDay].
AppSettings withKinds(
  AppSettings s,
  Set<ReminderKind> on,
  ContentLibrary content, {
  int? dhikrPerDay,
}) {
  var result = s;
  for (final kind in availableKinds(content)) {
    result = withKind(result, kind, on.contains(kind));
  }
  return dhikrPerDay == null || !on.contains(ReminderKind.dhikr)
      ? result
      : result.copyWith(nudges: result.nudges.copyWith(perDay: dhikrPerDay));
}

AppSettings withPreset(
  AppSettings s,
  ReminderPreset preset,
  ContentLibrary content,
) => withKinds(s, preset.kinds, content, dhikrPerDay: preset.dhikrPerDay);

/// The preset the switches stand for, or null when the user chose their own.
ReminderPreset? presetOf(AppSettings s, ContentLibrary content) {
  final kinds = availableKinds(content);
  final on = {
    for (final kind in kinds)
      if (isKindOn(s, kind)) kind,
  };
  for (final preset in ReminderPreset.values) {
    final wanted = preset.kinds.intersection(kinds);
    if (on.length == wanted.length &&
        on.containsAll(wanted) &&
        (!wanted.contains(ReminderKind.dhikr) ||
            s.nudges.perDay == preset.dhikrPerDay)) {
      return preset;
    }
  }
  return null;
}

/// Whether nearly every kind is on: then there is nothing left to offer.
bool mostKindsOn(AppSettings s, ContentLibrary content) =>
    availableKinds(content).where((k) => !isKindOn(s, k)).length <= 2;
