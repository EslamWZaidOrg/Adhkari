import 'dart:convert';

import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/sync.dart';
import 'package:adhkari/core/voice_settings.dart';
import 'package:adhkari/core/wird_code.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Locale, ThemeMode;

class ReminderSetting {
  const ReminderSetting({
    required this.minute,
    this.enabled = false,
    this.prayer,
    this.offset = defaultOffset,
    this.again = 0,
  });

  /// The prayer times each reminder can follow.
  static const prayers = {
    WirdKind.morning: [PrayerTime.fajr, PrayerTime.sunrise],
    WirdKind.evening: [PrayerTime.asr, PrayerTime.maghrib],
    WirdKind.sleep: [PrayerTime.isha],
  };
  static const defaultOffset = 15;
  static const maxOffset = 180;
  static const againChoices = [15, 30, 60];

  final bool enabled;

  /// Minutes after midnight. Used while [prayer] is null or no city is chosen.
  final int minute;

  /// The time the reminder follows, [offset] minutes later.
  final PrayerTime? prayer;
  final int offset;

  /// Minutes after which a wird that is still unread is said once more, or 0.
  /// Only the wird reminders use it.
  final int again;

  ReminderSetting copyWith({bool? enabled, int? offset, int? again}) =>
      ReminderSetting(
        enabled: enabled ?? this.enabled,
        minute: minute,
        prayer: prayer,
        offset: offset ?? this.offset,
        again: again ?? this.again,
      );

  ReminderSetting atMinute(int minute) => ReminderSetting(
    enabled: enabled,
    minute: minute,
    offset: offset,
    again: again,
  );

  ReminderSetting after(PrayerTime prayer) => ReminderSetting(
    enabled: enabled,
    minute: minute,
    prayer: prayer,
    offset: offset,
    again: again,
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'minute': minute,
    'prayer': prayer?.name,
    'offset': offset,
    if (again != 0) 'again': again,
  };

  /// For a reminder that may follow any of the five prayers. A damaged value
  /// falls back to [defaults].
  static ReminderSetting fromJson(Object? json, ReminderSetting defaults) =>
      switch (json) {
        {'enabled': final bool enabled, 'minute': final int minute}
            when minute >= 0 && minute < 24 * 60 =>
          ReminderSetting(
            enabled: enabled,
            minute: minute,
            prayer: PrayerAlerts.allPrayers
                .where((p) => p.name == json['prayer'])
                .firstOrNull,
          ),
        _ => defaults,
      };
}

enum AppLanguage {
  arabic('ar'),
  english('en');

  const AppLanguage(this.code);

  final String code;

  Locale get locale => Locale(code);
}

/// What a suggestion is, for its label and for the choice of notifications.
enum SuggestionType { quranDua, dua, dhikr, hadith }

/// The Quran as pages of the mushaf turned sideways, as one scroll, or with
/// each verse on a line of its own.
enum QuranLayout { pages, flow, verses }

/// How often the welcome card appears.
enum WelcomeMode { always, daily, off }

/// The dhikr notifications of the day and the Friday reminder.
class NudgeSettings {
  const NudgeSettings({
    this.enabled = false,
    this.perDay = defaultPerDay,
    this.from = 10 * 60,
    this.to = 21 * 60,
    this.types = const {...SuggestionType.values},
    this.friday = false,
    this.fridayMinute = 10 * 60,
  });

  /// Damaged values fall back to the defaults.
  factory NudgeSettings.fromJson(Object? json) {
    const defaults = NudgeSettings();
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
    final names = json['types'];
    final types = {
      if (names is List)
        for (final type in SuggestionType.values)
          if (names.contains(type.name)) type,
    };
    return NudgeSettings(
      enabled: flag('enabled', defaults.enabled),
      perDay: switch (json['perDay']) {
        final int n when perDayChoices.contains(n) => n,
        _ => defaults.perDay,
      },
      from: from < to ? from : defaults.from,
      to: from < to ? to : defaults.to,
      types: types.isEmpty ? defaults.types : types,
      friday: flag('friday', defaults.friday),
      fridayMinute: minute('fridayMinute', defaults.fridayMinute),
    );
  }

  static const perDayChoices = [1, 2, 3, 4, 5, 6, 7, 8];
  static const defaultPerDay = 3;

  final bool enabled;
  final int perDay;

  /// The window of the day, in minutes after midnight.
  final int from;
  final int to;
  final Set<SuggestionType> types;
  final bool friday;
  final int fridayMinute;

  NudgeSettings copyWith({
    bool? enabled,
    int? perDay,
    int? from,
    int? to,
    Set<SuggestionType>? types,
    bool? friday,
    int? fridayMinute,
  }) => NudgeSettings(
    enabled: enabled ?? this.enabled,
    perDay: perDay ?? this.perDay,
    from: from ?? this.from,
    to: to ?? this.to,
    types: types ?? this.types,
    friday: friday ?? this.friday,
    fridayMinute: fridayMinute ?? this.fridayMinute,
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'perDay': perDay,
    'from': from,
    'to': to,
    'types': [for (final type in types) type.name],
    'friday': friday,
    'fridayMinute': fridayMinute,
  };
}

/// The cards of Friday and Ramadan and their reminders, and those of the days
/// of fasting. The reminders are off until the user turns them on.
@immutable
class SeasonSettings {
  const SeasonSettings({
    this.enabled = true,
    this.suhoor = false,
    this.suhoorBefore = 45,
    this.iftar = false,
    this.iftarBefore = 15,
    this.friday = false,
    this.fridayBefore = 60,
    this.ramadanAsked = false,
    this.fridayAsked = false,
    this.imsak = false,
    this.imsakBefore = 10,
    this.mondayThursday = false,
    this.whiteDays = false,
    this.fastingMinute = 20 * 60,
  });

  /// Damaged values fall back to the defaults.
  factory SeasonSettings.fromJson(Object? json) {
    const defaults = SeasonSettings();
    if (json is! Map<String, dynamic>) return defaults;
    bool flag(String key, bool fallback) => switch (json[key]) {
      final bool value => value,
      _ => fallback,
    };
    int minutes(String key, List<int> choices, int fallback) =>
        switch (json[key]) {
          final int n when choices.contains(n) => n,
          _ => fallback,
        };
    return SeasonSettings(
      enabled: flag('enabled', defaults.enabled),
      suhoor: flag('suhoor', defaults.suhoor),
      suhoorBefore: minutes(
        'suhoorBefore',
        suhoorChoices,
        defaults.suhoorBefore,
      ),
      iftar: flag('iftar', defaults.iftar),
      iftarBefore: minutes('iftarBefore', iftarChoices, defaults.iftarBefore),
      friday: flag('friday', defaults.friday),
      fridayBefore: minutes(
        'fridayBefore',
        fridayChoices,
        defaults.fridayBefore,
      ),
      ramadanAsked: flag('ramadanAsked', defaults.ramadanAsked),
      fridayAsked: flag('fridayAsked', defaults.fridayAsked),
      imsak: flag('imsak', defaults.imsak),
      imsakBefore: minutes('imsakBefore', imsakChoices, defaults.imsakBefore),
      mondayThursday: flag('mondayThursday', defaults.mondayThursday),
      whiteDays: flag('whiteDays', defaults.whiteDays),
      fastingMinute: switch (json['fastingMinute']) {
        final int m when m >= 0 && m < 24 * 60 => m,
        _ => defaults.fastingMinute,
      },
    );
  }

  static const suhoorChoices = [15, 30, 45, 60, 90];
  static const iftarChoices = [5, 10, 15, 20, 30];
  static const fridayChoices = [30, 60, 90, 120];
  static const imsakChoices = [10, 20, 30];

  /// The whole of it: the cards and the reminders.
  final bool enabled;

  /// Minutes before fajr in Ramadan.
  final bool suhoor;
  final int suhoorBefore;

  /// Minutes before maghrib in Ramadan.
  final bool iftar;
  final int iftarBefore;

  /// Minutes before the maghrib of Friday.
  final bool friday;
  final int fridayBefore;

  /// The cards offer their reminders once: these were answered.
  final bool ramadanAsked;
  final bool fridayAsked;

  /// Minutes before fajr in Ramadan, to stop eating.
  final bool imsak;
  final int imsakBefore;

  /// The evening before, at [fastingMinute]. [enabled] does not stop these:
  /// they have no card.
  final bool mondayThursday;
  final bool whiteDays;
  final int fastingMinute;

  bool get anyReminder => enabled && (suhoor || iftar || friday || imsak);
  bool get anyFasting => mondayThursday || whiteDays;

  SeasonSettings copyWith({
    bool? enabled,
    bool? suhoor,
    int? suhoorBefore,
    bool? iftar,
    int? iftarBefore,
    bool? friday,
    int? fridayBefore,
    bool? ramadanAsked,
    bool? fridayAsked,
    bool? imsak,
    int? imsakBefore,
    bool? mondayThursday,
    bool? whiteDays,
    int? fastingMinute,
  }) => SeasonSettings(
    enabled: enabled ?? this.enabled,
    suhoor: suhoor ?? this.suhoor,
    suhoorBefore: suhoorBefore ?? this.suhoorBefore,
    iftar: iftar ?? this.iftar,
    iftarBefore: iftarBefore ?? this.iftarBefore,
    friday: friday ?? this.friday,
    fridayBefore: fridayBefore ?? this.fridayBefore,
    ramadanAsked: ramadanAsked ?? this.ramadanAsked,
    fridayAsked: fridayAsked ?? this.fridayAsked,
    imsak: imsak ?? this.imsak,
    imsakBefore: imsakBefore ?? this.imsakBefore,
    mondayThursday: mondayThursday ?? this.mondayThursday,
    whiteDays: whiteDays ?? this.whiteDays,
    fastingMinute: fastingMinute ?? this.fastingMinute,
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'suhoor': suhoor,
    'suhoorBefore': suhoorBefore,
    'iftar': iftar,
    'iftarBefore': iftarBefore,
    'friday': friday,
    'fridayBefore': fridayBefore,
    'ramadanAsked': ramadanAsked,
    'fridayAsked': fridayAsked,
    'imsak': imsak,
    'imsakBefore': imsakBefore,
    'mondayThursday': mondayThursday,
    'whiteDays': whiteDays,
    'fastingMinute': fastingMinute,
  };
}

/// "A note from Adhkari": one a day about noon, a dhikr or a friendly word
/// about a wird that is still waiting. On once the user accepts reminders.
@immutable
class AppMessage {
  const AppMessage({this.enabled = true, this.minute = 12 * 60});

  /// Damaged values fall back to the defaults.
  factory AppMessage.fromJson(Object? json) {
    const defaults = AppMessage();
    if (json is! Map<String, dynamic>) return defaults;
    return AppMessage(
      enabled: switch (json['enabled']) {
        final bool value => value,
        _ => defaults.enabled,
      },
      minute: switch (json['minute']) {
        final int m when m >= 0 && m < 24 * 60 => m,
        _ => defaults.minute,
      },
    );
  }

  final bool enabled;

  /// Minutes after midnight. It moves away from the other notifications.
  final int minute;

  AppMessage copyWith({bool? enabled, int? minute}) => AppMessage(
    enabled: enabled ?? this.enabled,
    minute: minute ?? this.minute,
  );

  Map<String, dynamic> toJson() => {'enabled': enabled, 'minute': minute};
}

/// What is heard at the time of one prayer: nothing, the short tone of the app,
/// or one of the [recordings].
@immutable
class PrayerSound {
  const PrayerSound._(this.name, {this.arabic = '', this.english = ''});

  /// No notification at the time of that prayer.
  static const none = PrayerSound._('none');

  /// The short tone of the app.
  static const tone = PrayerSound._('tone');

  /// The time of the prayer said aloud (features/reminders/voice).
  static const voice = PrayerSound._('voice');

  /// The adhans of the app, and the only list of them. One more is a line here
  /// and its sound files: docs/SOURCES.md says which, and where its license
  /// is written down. No recording of today is a call of fajr.
  static const recordings = [
    PrayerSound._(
      'aaqib',
      arabic: 'أذان بصوت عاقب عزيز',
      english: 'Adhan by Aaqib Azeez',
    ),
  ];

  static const values = [none, tone, voice, ...recordings];

  static PrayerSound? byName(Object? name) =>
      values.where((sound) => sound.name == name).firstOrNull;

  final String name;

  /// Who is heard, for a recording.
  final String arabic;
  final String english;

  bool get isAdhan => recordings.contains(this);

  /// The name of the recording among the files of the phone app.
  String get file => 'adhan_$name';
}

/// [ask]: somebody who updated has not seen the page of the sounds yet.
/// [waiting]: they put it off, and nothing new sounds. [on]: what was chosen is
/// in force, also on a new install.
enum SoundSetup { ask, waiting, on }

/// The notifications of the five prayers: one some minutes before each, and
/// one at its time. They need a chosen city; the choice is kept until then.
@immutable
class PrayerAlerts {
  const PrayerAlerts({
    this.enabled = false,
    this.prayers = allPrayers,
    this.before = defaultBefore,
    this.early = true,
    this.atTime = true,
    this.sounds = const {},
    this.volume = maxVolume,
    this.overSilent = true,
    this.spokenEarly = const {},
  });

  /// Damaged values fall back to the defaults.
  factory PrayerAlerts.fromJson(Object? json) {
    const defaults = PrayerAlerts();
    if (json is! Map<String, dynamic>) return defaults;
    final names = json['prayers'];
    bool flag(String key) => switch (json[key]) {
      final bool value => value,
      _ => true,
    };
    // Until 1.8 there was one alert, and `before` 0 meant at the time of the
    // prayer. Those settings have neither switch: both alerts are now on, with
    // the number of minutes that was chosen, or else the default.
    return PrayerAlerts(
      enabled: switch (json['enabled']) {
        final bool value => value,
        _ => defaults.enabled,
      },
      prayers: names is List
          ? {
              for (final prayer in allPrayers)
                if (names.contains(prayer.name)) prayer,
            }
          : defaults.prayers,
      before: switch (json['before']) {
        final int n when beforeChoices.contains(n) => n,
        _ => defaults.before,
      },
      early: flag('early'),
      atTime: flag('atTime'),
      // Settings from before the adhan have no sounds: every prayer keeps the
      // short tone.
      sounds: switch (json['sounds']) {
        final Map<String, dynamic> stored => {
          for (final prayer in allPrayers)
            prayer: ?PrayerSound.byName(stored[prayer.name]),
        },
        _ => defaults.sounds,
      },
      volume: switch (json['volume']) {
        final int v when v >= minVolume && v <= maxVolume => v,
        _ => defaults.volume,
      },
      overSilent: flag('overSilent'),
      spokenEarly: switch (json['spokenEarly']) {
        final List<dynamic> stored => {
          for (final prayer in allPrayers)
            if (stored.contains(prayer.name)) prayer,
        },
        _ => defaults.spokenEarly,
      },
    );
  }

  /// Sunrise is not a prayer.
  static const allPrayers = {
    PrayerTime.fajr,
    PrayerTime.dhuhr,
    PrayerTime.asr,
    PrayerTime.maghrib,
    PrayerTime.isha,
  };
  static const beforeChoices = [5, 10, 15, 20, 30, 45, 60];
  static const defaultBefore = 15;
  static const minVolume = 20;
  static const maxVolume = 100;

  final bool enabled;
  final Set<PrayerTime> prayers;

  /// How many minutes before the prayer the early alert comes.
  final int before;

  /// The alert [before] the prayer.
  final bool early;

  /// The alert at the time of the prayer.
  final bool atTime;

  /// What the user chose per prayer; one that is not here has the short tone.
  final Map<PrayerTime, PrayerSound> sounds;

  /// How loud the adhan is played, in percent of the volume of the phone. Only
  /// Android lets an app choose it.
  final int volume;

  /// The adhan sounds as an alarm does, on a silent or vibrating phone too.
  /// Android only.
  final bool overSilent;

  /// The prayers whose alert before them is said aloud, not a tone.
  final Set<PrayerTime> spokenEarly;

  /// Whether any prayer has the full adhan at its time.
  bool get adhanOn => allPrayers.any((prayer) => heardAt(prayer).isAdhan);

  /// All five prayers with the full adhan, or the ones that have it back to
  /// the short tone.
  PrayerAlerts withAdhan(bool on) => on
      ? copyWith(
          enabled: true,
          early: enabled && early,
          atTime: true,
          prayers: allPrayers,
          sounds: {
            for (final prayer in allPrayers)
              prayer: PrayerSound.recordings.first,
          },
        )
      : copyWith(
          sounds: {
            for (final MapEntry(:key, :value) in sounds.entries)
              key: value.isAdhan ? PrayerSound.tone : value,
          },
        );

  PrayerSound soundOf(PrayerTime prayer) => sounds[prayer] ?? PrayerSound.tone;

  /// What is heard at the time of [prayer] as things stand.
  PrayerSound heardAt(PrayerTime prayer) =>
      atTimeOn && prayers.contains(prayer) ? soundOf(prayer) : PrayerSound.none;

  bool get earlyOn => enabled && early;
  bool get atTimeOn => enabled && atTime;

  /// Whether [prayer] is announced.
  bool rings(PrayerTime prayer) =>
      enabled &&
      prayers.contains(prayer) &&
      (early || (atTime && soundOf(prayer) != PrayerSound.none));

  PrayerAlerts copyWith({
    bool? enabled,
    Set<PrayerTime>? prayers,
    int? before,
    bool? early,
    bool? atTime,
    Map<PrayerTime, PrayerSound>? sounds,
    int? volume,
    bool? overSilent,
    Set<PrayerTime>? spokenEarly,
  }) => PrayerAlerts(
    enabled: enabled ?? this.enabled,
    prayers: prayers ?? this.prayers,
    before: before ?? this.before,
    early: early ?? this.early,
    atTime: atTime ?? this.atTime,
    sounds: sounds ?? this.sounds,
    volume: volume ?? this.volume,
    overSilent: overSilent ?? this.overSilent,
    spokenEarly: spokenEarly ?? this.spokenEarly,
  );

  /// [sounds] without the silent ones: a prayer or the alerts at the time that
  /// are switched on again must be heard.
  Map<PrayerTime, PrayerSound> _heard([PrayerTime? only]) => {
    for (final MapEntry(:key, :value) in sounds.entries)
      if (value != PrayerSound.none || (only != null && key != only))
        key: value,
  };

  /// [sound] chosen for [prayer] at its time. Nothing else starts to ring
  /// because of it: when the alerts at the time were off, the other prayers
  /// stay silent then.
  PrayerAlerts withSound(PrayerTime prayer, PrayerSound sound) {
    if (sound == PrayerSound.none) {
      return copyWith(sounds: {...sounds, prayer: sound});
    }
    return copyWith(
      enabled: true,
      early: enabled && early,
      atTime: true,
      prayers: {if (enabled) ...prayers, prayer},
      sounds: {
        ...sounds,
        if (!atTimeOn)
          for (final other in allPrayers) other: PrayerSound.none,
        prayer: sound,
      },
    );
  }

  /// One of the two alerts switched, the other as it is shown. With both off
  /// everything is off, and both are remembered as on for the next time.
  PrayerAlerts withAlerts({bool? early, bool? atTime}) {
    final first = early ?? earlyOn;
    final second = atTime ?? atTimeOn;
    return first || second
        ? copyWith(
            enabled: true,
            early: first,
            atTime: second,
            sounds: second && !atTimeOn ? _heard() : null,
          )
        : copyWith(enabled: false, early: true, atTime: true, sounds: _heard());
  }

  /// One prayer turned on or off. Turning on a bell while everything is off
  /// gives that prayer alone, and the last bell to go turns everything off and
  /// forgets no choice.
  PrayerAlerts withPrayer(PrayerTime prayer, bool on) {
    if (on) {
      return copyWith(
        enabled: true,
        prayers: {if (enabled) ...prayers, prayer},
        sounds: _heard(prayer),
      );
    }
    final rest = prayers.difference({prayer});
    return rest.isEmpty
        ? copyWith(enabled: false, prayers: allPrayers)
        : copyWith(prayers: rest);
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'prayers': [for (final prayer in prayers) prayer.name],
    'before': before,
    'early': early,
    'atTime': atTime,
    'sounds': {
      for (final MapEntry(:key, :value) in sounds.entries) key.name: value.name,
    },
    'volume': volume,
    'overSilent': overSilent,
    'spokenEarly': [for (final prayer in spokenEarly) prayer.name],
  };
}

/// A reminder with a switch and one number: the minute of the day of a daily
/// one, or how many minutes after each prayer.
@immutable
class ExtraReminder {
  const ExtraReminder(this.value, {this.enabled = false});

  /// Damaged values fall back to [defaults].
  factory ExtraReminder.fromJson(Object? json, ExtraReminder defaults) =>
      json is! Map<String, dynamic>
      ? defaults
      : ExtraReminder(switch (json['value']) {
          final int n when n >= 0 && n < 24 * 60 => n,
          _ => defaults.value,
        }, enabled: json['enabled'] == true);

  static const afterPrayerChoices = [5, 10, 15, 20, 30, 45, 60];

  final bool enabled;
  final int value;

  ExtraReminder copyWith({bool? enabled, int? value}) =>
      ExtraReminder(value ?? this.value, enabled: enabled ?? this.enabled);

  Map<String, dynamic> toJson() => {'enabled': enabled, 'value': value};
}

/// The two sizes of a shared picture. A story that cannot hold its text is
/// split into a series of pages.
enum ShareFormat { story, post }

/// What the user chose last time in the share sheet.
@immutable
class SharePrefs {
  const SharePrefs({
    this.look,
    this.format = ShareFormat.story,
    this.virtue,
    this.times = true,
    this.occasion = true,
    this.source = true,
    this.grade = true,
    this.verses = true,
    this.translation = true,
    this.withText = true,
    this.qr = true,
    this.senderName = '',
  });

  /// Damaged values fall back to the defaults.
  factory SharePrefs.fromJson(Object? json) {
    const defaults = SharePrefs();
    if (json is! Map<String, dynamic>) return defaults;
    bool flag(String key, bool fallback) => switch (json[key]) {
      final bool value => value,
      _ => fallback,
    };
    return SharePrefs(
      // Ivory became the first look: a choice from before that is forgotten
      // once.
      look: switch ((json['looks'], json['look'])) {
        (_looks, final String name) => name,
        _ => null,
      },
      format: ShareFormat.values.asNameMap()[json['format']] ?? defaults.format,
      virtue: switch (json['virtue']) {
        final bool value => value,
        _ => null,
      },
      times: flag('times', defaults.times),
      occasion: flag('occasion', defaults.occasion),
      source: flag('source', defaults.source),
      grade: flag('grade', defaults.grade),
      verses: flag('verses', defaults.verses),
      translation: flag('translation', defaults.translation),
      // A new name: the words now go with the picture until switched off, and
      // the "no" that every phone stored before was never chosen.
      withText: flag('sendWords', defaults.withText),
      qr: flag('qr', defaults.qr),
      senderName: switch (json['senderName']) {
        final String name => cleanWirdName(name),
        _ => defaults.senderName,
      },
    );
  }

  /// Raised when the choice of a look has to start over.
  static const _looks = 2;

  /// The name of the look, or null until one is picked: then it is the first.
  final String? look;
  final ShareFormat format;

  /// Null until switched: the virtue is then shown when it fits well.
  final bool? virtue;
  final bool times;
  final bool occasion;

  /// Who recorded it.
  final bool source;
  final bool grade;

  /// The surah and the numbers of the verses.
  final bool verses;
  final bool translation;

  /// Whether the text is sent next to the picture.
  final bool withText;

  /// The download code of the app, while the app has a public link.
  final bool qr;

  /// The name last typed to send with a link. It stays on the phone.
  final String senderName;

  SharePrefs copyWith({
    String? look,
    ShareFormat? format,
    bool? virtue,
    bool? times,
    bool? occasion,
    bool? source,
    bool? grade,
    bool? verses,
    bool? translation,
    bool? withText,
    bool? qr,
    String? senderName,
  }) => SharePrefs(
    look: look ?? this.look,
    format: format ?? this.format,
    virtue: virtue ?? this.virtue,
    times: times ?? this.times,
    occasion: occasion ?? this.occasion,
    source: source ?? this.source,
    grade: grade ?? this.grade,
    verses: verses ?? this.verses,
    translation: translation ?? this.translation,
    withText: withText ?? this.withText,
    qr: qr ?? this.qr,
    senderName: senderName ?? this.senderName,
  );

  Map<String, dynamic> toJson() => {
    'looks': _looks,
    'look': look,
    'format': format.name,
    'virtue': virtue,
    'times': times,
    'occasion': occasion,
    'source': source,
    'grade': grade,
    'verses': verses,
    'translation': translation,
    'sendWords': withText,
    'qr': qr,
    'senderName': senderName,
  };
}

/// The quiet suggestion to send a dhikr after a finished wird: at most once a
/// day, and not after it was waved away [maxDismissals] times in a row, until
/// the user shares something by themselves.
@immutable
class SendOffer {
  const SendOffer({this.enabled = true, this.shownDay, this.dismissals = 0});

  /// Damaged values fall back to the defaults.
  factory SendOffer.fromJson(Object? json) {
    const defaults = SendOffer();
    if (json is! Map<String, dynamic>) return defaults;
    return SendOffer(
      enabled: switch (json['enabled']) {
        final bool value => value,
        _ => defaults.enabled,
      },
      shownDay: switch (json['shownDay']) {
        final String day => day,
        _ => null,
      },
      dismissals: switch (json['dismissals']) {
        final int n when n >= 0 => n,
        _ => defaults.dismissals,
      },
    );
  }

  static const maxDismissals = 3;

  /// Turned off for good in the settings.
  final bool enabled;

  /// The day key of the last time it appeared.
  final String? shownDay;

  /// How many times in a row it was dismissed.
  final int dismissals;

  bool mayShowOn(String day) =>
      enabled && dismissals < maxDismissals && shownDay != day;

  SendOffer shownOn(String day) => copyWith(shownDay: day);

  SendOffer dismissed() => copyWith(dismissals: dismissals + 1);

  /// Something was shared, or the suggestion was taken.
  SendOffer shared() => copyWith(dismissals: 0);

  SendOffer copyWith({bool? enabled, String? shownDay, int? dismissals}) =>
      SendOffer(
        enabled: enabled ?? this.enabled,
        shownDay: shownDay ?? this.shownDay,
        dismissals: dismissals ?? this.dismissals,
      );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'shownDay': shownDay,
    'dismissals': dismissals,
  };
}

/// The daily suggestion on the home screen to send the app to someone.
@immutable
class AppOffer {
  const AppOffer({this.enabled = true, this.doneDay});

  /// Damaged values fall back to the defaults.
  factory AppOffer.fromJson(Object? json) => json is! Map<String, dynamic>
      ? const AppOffer()
      : AppOffer(
          enabled: json['enabled'] != false,
          doneDay: switch (json['doneDay']) {
            final String day => day,
            _ => null,
          },
        );

  /// Turned off for good in the settings.
  final bool enabled;

  /// The day key of the last day on which the app was sent or the suggestion
  /// was waved away. It comes back on the next day.
  final String? doneDay;

  bool showsOn(String day) => enabled && doneDay != day;

  AppOffer doneOn(String day) => AppOffer(enabled: enabled, doneDay: day);

  Map<String, dynamic> toJson() => {'enabled': enabled, 'doneDay': doneDay};
}

/// How often the user shared something, counted on the phone only.
@immutable
class ShareStats {
  const ShareStats({this.total = 0, this.lastDay, this.onLastDay = 0});

  /// Damaged values fall back to the defaults.
  factory ShareStats.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return const ShareStats();
    int count(String key) => switch (json[key]) {
      final int n when n >= 0 => n,
      _ => 0,
    };
    return ShareStats(
      total: count('total'),
      lastDay: switch (json['lastDay']) {
        final String day => day,
        _ => null,
      },
      onLastDay: count('onLastDay'),
    );
  }

  final int total;

  /// The day key of the last share, and how many there were on that day.
  final String? lastDay;
  final int onLastDay;

  int on(String day) => lastDay == day ? onLastDay : 0;

  ShareStats sharedOn(String day) =>
      ShareStats(total: total + 1, lastDay: day, onLastDay: on(day) + 1);

  Map<String, dynamic> toJson() => {
    'total': total,
    'lastDay': lastDay,
    'onLastDay': onLastDay,
  };
}

/// The two weekly pictures.
enum ShareSlot {
  thursday(DateTime.thursday),
  friday(DateTime.friday);

  const ShareSlot(this.weekday);

  final int weekday;

  static ShareSlot? on(DateTime date) =>
      values.where((s) => s.weekday == date.weekday).firstOrNull;
}

/// The notifications that offer a picture to share: one of the day, and the two
/// weekly ones, which take its place on their days.
@immutable
class SharePictures {
  const SharePictures({
    this.daily = false,
    this.dailyMinute = 20 * 60,
    this.thursday = false,
    this.thursdayMinute = 17 * 60,
    this.friday = false,
    this.fridayMinute = 9 * 60,
  });

  /// Damaged values fall back to the defaults. Settings from before the weekly
  /// pictures have no key: they are [on] for who had reminders. Settings from
  /// before the daily one follow the weekly choice.
  factory SharePictures.fromJson(Object? json, {bool on = false}) {
    const defaults = SharePictures();
    if (json is! Map<String, dynamic>) {
      return SharePictures(daily: on, thursday: on, friday: on);
    }
    bool flag(String key, bool fallback) => switch (json[key]) {
      final bool value => value,
      _ => fallback,
    };
    int minute(String key, int fallback) => switch (json[key]) {
      final int m when m >= 0 && m < 24 * 60 => m,
      _ => fallback,
    };
    final thursday = flag('thursday', defaults.thursday);
    final friday = flag('friday', defaults.friday);
    return SharePictures(
      daily: flag('daily', thursday || friday),
      dailyMinute: minute('dailyMinute', defaults.dailyMinute),
      thursday: thursday,
      thursdayMinute: minute('thursdayMinute', defaults.thursdayMinute),
      friday: friday,
      fridayMinute: minute('fridayMinute', defaults.fridayMinute),
    );
  }

  final bool daily;
  final int dailyMinute;
  final bool thursday;
  final int thursdayMinute;
  final bool friday;
  final int fridayMinute;

  bool get any => daily || thursday || friday;

  /// Whether [slot] is announced; null is the picture of the day.
  bool isOn(ShareSlot? slot) => switch (slot) {
    null => daily,
    ShareSlot.thursday => thursday,
    ShareSlot.friday => friday,
  };

  int minuteOf(ShareSlot? slot) => switch (slot) {
    null => dailyMinute,
    ShareSlot.thursday => thursdayMinute,
    ShareSlot.friday => fridayMinute,
  };

  /// What is announced on the calendar day of [date], if anything: the weekly
  /// picture of that day when it is on, and otherwise the one of the day.
  ({ShareSlot? slot})? announcedOn(DateTime date) {
    final slot = ShareSlot.on(date);
    if (slot != null && isOn(slot)) return (slot: slot);
    return daily ? (slot: null) : null;
  }

  /// All three switched together.
  SharePictures withAll({required bool on}) => withSlot(
    null,
    on: on,
  ).withSlot(ShareSlot.thursday, on: on).withSlot(ShareSlot.friday, on: on);

  /// One slot switched or moved, the others as they are.
  SharePictures withSlot(ShareSlot? slot, {bool? on, int? minute}) {
    bool flag(ShareSlot? s) => s == slot ? on ?? isOn(s) : isOn(s);
    int time(ShareSlot? s) => s == slot ? minute ?? minuteOf(s) : minuteOf(s);
    return SharePictures(
      daily: flag(null),
      dailyMinute: time(null),
      thursday: flag(ShareSlot.thursday),
      thursdayMinute: time(ShareSlot.thursday),
      friday: flag(ShareSlot.friday),
      fridayMinute: time(ShareSlot.friday),
    );
  }

  Map<String, dynamic> toJson() => {
    'daily': daily,
    'dailyMinute': dailyMinute,
    'thursday': thursday,
    'thursdayMinute': thursdayMinute,
    'friday': friday,
    'fridayMinute': fridayMinute,
  };
}

class AppSettings {
  const AppSettings({
    this.fontSize = 26,
    this.quranFontSize = defaultQuranFontSize,
    this.quranLayout = QuranLayout.pages,
    this.themeMode = ThemeMode.light,
    this.haptics = true,
    this.volumeCount = false,
    this.autoAdvance = true,
    this.easternDigits = true,
    this.seniorMode = false,
    this.bounds = const DayBounds(),
    this.reminders = defaultReminders,
    this.onboarded = false,
    this.soundSetup = SoundSetup.on,
    this.autostartSeen = false,
    this.secondsPerWord = defaultSecondsPerWord,
    this.language = AppLanguage.arabic,
    this.showTranslation = false,
    this.showTransliteration = false,
    this.prayer,
    this.hijriAdjustment = 0,
    this.seasons = const SeasonSettings(),
    this.hijriChosen = false,
    this.instantNews = true,
    this.instantNewsAsked = false,
    this.welcome = WelcomeMode.always,
    this.nudges = const NudgeSettings(),
    this.muted = false,
    this.nudgeOfferDone = false,
    this.prayerAlerts = const PrayerAlerts(),
    this.offerSeen = 0,
    this.blockedNoticeDone = false,
    this.onTimeNoticeDone = false,
    this.share = const SharePrefs(),
    this.pictures = const SharePictures(),
    this.sendOffer = const SendOffer(),
    this.appOffer = const AppOffer(),
    this.shareStats = const ShareStats(),
    this.noticeDay,
    this.message = const AppMessage(enabled: false),
    this.libraryNews = true,
    this.pinned = false,
    this.popup = false,
    this.lockCard = false,
    this.afterPrayer = defaultAfterPrayer,
    this.myWirdReminder = defaultMyWirdReminder,
    this.memorizeReminder = defaultMemorizeReminder,
    this.khatmaReminder = defaultKhatmaReminder,
    this.quranReminder = defaultQuranReminder,
    this.voice = const VoiceSettings(),
  });

  /// Unknown or damaged values fall back to the defaults.
  factory AppSettings.fromJson(Map<String, dynamic> json) {
    const defaults = AppSettings();
    T read<T>(String key, T fallback) =>
        json[key] is T ? json[key] as T : fallback;
    int minute(Object? value, int fallback) =>
        value is int && value >= 0 && value < 24 * 60 ? value : fallback;

    final bounds = DayBounds(
      morning: minute(json['morningStart'], defaults.bounds.morning),
      evening: minute(json['eveningStart'], defaults.bounds.evening),
      sleep: minute(json['sleepStart'], defaults.bounds.sleep),
    );
    // Until 1.10 the reminders came at fixed hours and the after-prayer one 20
    // minutes on. Who never changed those gets the new times, once.
    final before110 = !json.containsKey('pinned');
    final reminders = read<Map<String, dynamic>>('reminders', const {});
    var nudges = NudgeSettings.fromJson(json['nudges']);
    // From before the note of the app: two dhikr a day was the default then,
    // and with the note and the picture it would be four messages.
    if (!json.containsKey('message') && nudges.perDay == 2) {
      nudges = nudges.copyWith(perDay: 1);
    }
    final prayerAlerts = PrayerAlerts.fromJson(json['prayerAlerts']);
    final reminded =
        reminders.values.any((r) => r is Map && r['enabled'] == true) ||
        nudges.enabled ||
        nudges.friday ||
        prayerAlerts.enabled;
    return AppSettings(
      fontSize: read<num>(
        'fontSize',
        defaults.fontSize,
      ).toDouble().clamp(minFontSize, maxFontSize),
      quranFontSize: read<num>(
        'quranFontSize',
        defaultQuranFontSize,
      ).toDouble().clamp(minFontSize, maxFontSize),
      quranLayout:
          QuranLayout.values.asNameMap()[json['quranLayout']] ??
          defaults.quranLayout,
      themeMode: _themeMode(json, defaults.themeMode),
      haptics: read('haptics', defaults.haptics),
      volumeCount: read('volumeCount', defaults.volumeCount),
      autoAdvance: read('autoAdvance', defaults.autoAdvance),
      easternDigits: read('easternDigits', defaults.easternDigits),
      seniorMode: read('seniorMode', defaults.seniorMode),
      bounds: bounds.isValid ? bounds : defaults.bounds,
      reminders: {
        for (final MapEntry(key: kind, value: fallback)
            in defaultReminders.entries)
          kind: switch (reminders[kind.category]) {
            {'minute': final int m} && final r
                when before110 && r['prayer'] == null && m == fallback.minute =>
              fallback.copyWith(enabled: r['enabled'] == true),
            {'enabled': final bool enabled, 'minute': final int m} && final r =>
              ReminderSetting(
                enabled: enabled,
                minute: minute(m, fallback.minute),
                prayer: ReminderSetting.prayers[kind]!
                    .where((p) => p.name == r['prayer'])
                    .firstOrNull,
                offset: switch (r['offset']) {
                  final int o when o >= 0 && o <= ReminderSetting.maxOffset =>
                    o,
                  _ => ReminderSetting.defaultOffset,
                },
                again: switch (r['again']) {
                  final int a when ReminderSetting.againChoices.contains(a) =>
                    a,
                  _ => 0,
                },
              ),
            _ => fallback,
          },
      },
      onboarded: read('onboarded', defaults.onboarded),
      secondsPerWord: read<num>(
        'secondsPerWord',
        defaultSecondsPerWord,
      ).toDouble().clamp(0.1, 3.0),
      language: AppLanguage.values.firstWhere(
        (l) => l.code == json['language'],
        orElse: () => defaults.language,
      ),
      showTranslation: read('showTranslation', defaults.showTranslation),
      showTransliteration: read(
        'showTransliteration',
        defaults.showTransliteration,
      ),
      prayer: PrayerSettings.fromJson(json['prayer']),
      hijriAdjustment: switch (json['hijriAdjustment']) {
        final int days
            when days >= -maxHijriAdjustment && days <= maxHijriAdjustment =>
          days,
        _ => defaults.hijriAdjustment,
      },
      seasons: SeasonSettings.fromJson(json['seasons']),
      // From before it was kept: who moved the date had chosen to.
      hijriChosen: read('hijriChosen', (json['hijriAdjustment'] ?? 0) != 0),
      // On unless the user said no. Who never answered the old question has
      // false stored, which was not a choice.
      instantNews:
          !read('instantNewsAsked', false) ||
          read('instantNews', defaults.instantNews),
      instantNewsAsked: read('instantNewsAsked', defaults.instantNewsAsked),
      welcome:
          WelcomeMode.values.asNameMap()[json['welcome']] ?? defaults.welcome,
      nudges: nudges,
      muted: read('muted', defaults.muted),
      nudgeOfferDone: read('nudgeOfferDone', defaults.nudgeOfferDone),
      prayerAlerts: prayerAlerts,
      // Until 1.8 this was a bool: true is the first offer.
      offerSeen: switch (json['remindersAsked']) {
        true => 1,
        final int version when version > 0 => version,
        _ => 0,
      },
      blockedNoticeDone: read('blockedNoticeDone', defaults.blockedNoticeDone),
      onTimeNoticeDone: read('onTimeNoticeDone', defaults.onTimeNoticeDone),
      share: SharePrefs.fromJson(json['share']),
      pictures: SharePictures.fromJson(json['pictures'], on: reminded),
      sendOffer: SendOffer.fromJson(json['sendOffer']),
      appOffer: AppOffer.fromJson(json['appOffer']),
      shareStats: ShareStats.fromJson(json['shareStats']),
      noticeDay: switch (json['noticeDay']) {
        final String day => day,
        _ => null,
      },
      libraryNews: read('libraryNews', defaults.libraryNews),
      pinned: read('pinned', defaults.pinned),
      popup: read('popup', defaults.popup),
      lockCard: read('lockCard', defaults.lockCard),
      message: json.containsKey('message')
          ? AppMessage.fromJson(json['message'])
          // Whoever already asked for reminders hears it; nobody else does.
          : AppMessage(enabled: reminded),
      afterPrayer: switch (ExtraReminder.fromJson(
        json['afterPrayer'],
        defaultAfterPrayer,
      )) {
        final old when before110 && old.value == 20 => old.copyWith(
          value: defaultAfterPrayer.value,
        ),
        final chosen => chosen,
      },
      myWirdReminder: ExtraReminder.fromJson(
        json['myWirdReminder'],
        defaultMyWirdReminder,
      ),
      memorizeReminder: ExtraReminder.fromJson(
        json['memorizeReminder'],
        defaultMemorizeReminder,
      ),
      khatmaReminder: ReminderSetting.fromJson(
        json['khatmaReminder'],
        defaultKhatmaReminder,
      ),
      voice: VoiceSettings.fromJson(json['voice']),
      // From before the page of the sounds: it is shown once. Who stopped
      // every notification keeps that and is not asked.
      soundSetup:
          SoundSetup.values.asNameMap()[json['soundSetup']] ??
          (read('muted', defaults.muted) ? SoundSetup.on : SoundSetup.ask),
      autostartSeen: read('autostartSeen', defaults.autostartSeen),
      quranReminder: ExtraReminder.fromJson(
        json['quranReminder'],
        defaultQuranReminder,
      ),
    );
  }

  /// A phone that never had the app: the adhan at all five prayers and the
  /// spoken dhikr are on. They are heard once a city is chosen and
  /// notifications are allowed.
  static AppSettings newInstall() => AppSettings(
    prayerAlerts: const PrayerAlerts().withAdhan(true),
    voice: const VoiceSettings(enabled: true),
  );

  static const minFontSize = 20.0;
  static const maxFontSize = 44.0;
  static const seniorFontSize = 34.0;
  static const defaultQuranFontSize = 28.0;
  static const defaultSecondsPerWord = 0.6;
  static const maxHijriAdjustment = 2;

  /// The version of the offer of reminders. Raised when there is something new
  /// to offer to who has not turned most of them on.
  static const offerVersion = 2;

  /// Ten minutes after the call to prayer.
  static const defaultAfterPrayer = ExtraReminder(10);
  static const defaultMyWirdReminder = ExtraReminder(19 * 60);
  static const defaultMemorizeReminder = ExtraReminder(21 * 60);

  /// Off until the user asks for it.
  static const defaultKhatmaReminder = ReminderSetting(minute: 20 * 60);

  /// The daily reading of the Quran, off until asked for.
  static const defaultQuranReminder = ExtraReminder(20 * 60 + 30);
  static const defaultReminders = {
    // With a city they follow the prayers: after Fajr, when the day begins,
    // after Asr, and after Isha. The minutes are for who has no city.
    WirdKind.morning: ReminderSetting(
      minute: 6 * 60,
      prayer: PrayerTime.fajr,
      offset: 30,
    ),
    WirdKind.evening: ReminderSetting(
      minute: 17 * 60,
      prayer: PrayerTime.asr,
      offset: 30,
    ),
    WirdKind.sleep: ReminderSetting(
      minute: 22 * 60,
      prayer: PrayerTime.isha,
      offset: 45,
    ),
  };

  final double fontSize;

  /// The text size of the Quran reader, and how it lays the verses out.
  final double quranFontSize;
  final QuranLayout quranLayout;
  final ThemeMode themeMode;
  final bool haptics;
  final bool volumeCount;
  final bool autoAdvance;
  final bool easternDigits;
  final bool seniorMode;

  /// The times chosen by the user. Use [boundsAt] to work with the clock.
  final DayBounds bounds;
  final Map<WirdKind, ReminderSetting> reminders;
  final bool onboarded;

  /// Where the page of the adhan and the spoken dhikr stands.
  final SoundSetup soundSetup;

  /// The maker's page that lets the app start by itself was opened. Nothing
  /// tells whether the switch there was turned on.
  final bool autostartSeen;

  /// Reading speed, learned on the device from the time between counts.
  final double secondsPerWord;

  final AppLanguage language;
  final bool showTranslation;
  final bool showTransliteration;

  /// Null until a city is chosen.
  final PrayerSettings? prayer;

  /// Days added to the calculated Hijri date, to follow the local moon
  /// sighting. From -[maxHijriAdjustment] to [maxHijriAdjustment].
  final int hijriAdjustment;

  final SeasonSettings seasons;

  /// Instant news, by push: on unless switched off (the owner's choice). The
  /// phone gets a number for notifications only while they are allowed too.
  final bool instantNews;

  /// The user chose [instantNews] themselves.
  final bool instantNewsAsked;

  /// The user set [hijriAdjustment] themselves, so no other correction counts.
  final bool hijriChosen;

  final WelcomeMode welcome;
  final NudgeSettings nudges;

  /// Stops every notification and keeps what was chosen.
  final bool muted;

  /// The offer of a daily dhikr was accepted or dismissed.
  final bool nudgeOfferDone;

  final PrayerAlerts prayerAlerts;

  /// The version of the offer of reminders that was answered, in the
  /// introduction or after it. 0 for none.
  final int offerSeen;

  /// The notice that notifications are blocked was dismissed.
  final bool blockedNoticeDone;
  final bool onTimeNoticeDone;

  final SharePrefs share;

  final SharePictures pictures;
  final SendOffer sendOffer;

  final AppOffer appOffer;

  final ShareStats shareStats;

  /// The day key on which the notice of the home screen was dismissed.
  final String? noticeDay;
  final AppMessage message;

  /// Tell when something new is in the online library.
  final bool libraryNews;

  /// A dhikr that stays in the notification shade.
  final bool pinned;

  /// A short dhikr over the screen now and then.
  final bool popup;

  /// A quiet notification on the lock screen of Android with the next prayer
  /// and the progress of the current wird.
  final bool lockCard;

  /// The after-prayer adhkar, [ExtraReminder.value] minutes after each prayer.
  final ExtraReminder afterPrayer;

  /// The daily reminders of the user's own wird and of the reviews.
  final ExtraReminder myWirdReminder;
  final ExtraReminder memorizeReminder;
  final ReminderSetting khatmaReminder;
  final ExtraReminder quranReminder;
  final VoiceSettings voice;

  /// With a city, the morning starts at Fajr and the evening at Asr of that
  /// day. The start of the sleep time is always the user's.
  DayBounds boundsAt(DateTime time) {
    final times = prayer?.timesOn(time);
    if (times == null) return bounds;
    final fajr = times[PrayerTime.fajr]!;
    final asr = times[PrayerTime.asr]!;
    final day = dayKey(time);
    // Fails in the far north, or when the phone is in another time zone.
    if (dayKey(fajr) != day || dayKey(asr) != day) return bounds;
    final followed = bounds.startingAt(
      morning: fajr.hour * 60 + fajr.minute,
      evening: asr.hour * 60 + asr.minute,
    );
    return followed.isValid ? followed : bounds;
  }

  /// The day a reading at [time] belongs to.
  String dayKeyAt(DateTime time) => boundsAt(time).dayKeyAt(time);

  /// When the reminder of [kind] is due on the calendar day of [date].
  DateTime reminderOn(WirdKind kind, DateTime date) {
    final reminder = reminders[kind]!;
    final times = reminder.prayer == null ? null : prayer?.timesOn(date);
    if (times != null) {
      return times[reminder.prayer]!.add(Duration(minutes: reminder.offset));
    }
    // Built from calendar fields, so the wall-clock time survives DST changes.
    return DateTime(
      date.year,
      date.month,
      date.day,
      reminder.minute ~/ 60,
      reminder.minute % 60,
    );
  }

  double get readingFontSize =>
      seniorMode && fontSize < seniorFontSize ? seniorFontSize : fontSize;

  bool get usesEasternDigits => easternDigits && language == AppLanguage.arabic;

  double get quranReadingFontSize =>
      seniorMode && quranFontSize < seniorFontSize
      ? seniorFontSize
      : quranFontSize;

  String number(int value) => formatNumber(value, eastern: usesEasternDigits);

  AppSettings copyWith({
    double? fontSize,
    double? quranFontSize,
    QuranLayout? quranLayout,
    ThemeMode? themeMode,
    bool? haptics,
    bool? volumeCount,
    bool? autoAdvance,
    bool? easternDigits,
    bool? seniorMode,
    DayBounds? bounds,
    Map<WirdKind, ReminderSetting>? reminders,
    bool? onboarded,
    SoundSetup? soundSetup,
    bool? autostartSeen,
    double? secondsPerWord,
    AppLanguage? language,
    bool? showTranslation,
    bool? showTransliteration,
    PrayerSettings? prayer,
    int? hijriAdjustment,
    bool? instantNews,
    SeasonSettings? seasons,
    WelcomeMode? welcome,
    NudgeSettings? nudges,
    bool? muted,
    bool? nudgeOfferDone,
    PrayerAlerts? prayerAlerts,
    int? offerSeen,
    bool? blockedNoticeDone,
    bool? onTimeNoticeDone,
    SharePrefs? share,
    SharePictures? pictures,
    SendOffer? sendOffer,
    AppOffer? appOffer,
    ShareStats? shareStats,
    String? noticeDay,
    AppMessage? message,
    bool? libraryNews,
    bool? pinned,
    bool? popup,
    bool? lockCard,
    ExtraReminder? afterPrayer,
    ExtraReminder? myWirdReminder,
    ExtraReminder? memorizeReminder,
    ReminderSetting? khatmaReminder,
    ExtraReminder? quranReminder,
    VoiceSettings? voice,
  }) => AppSettings(
    fontSize: fontSize ?? this.fontSize,
    quranFontSize: quranFontSize ?? this.quranFontSize,
    quranLayout: quranLayout ?? this.quranLayout,
    themeMode: themeMode ?? this.themeMode,
    haptics: haptics ?? this.haptics,
    volumeCount: volumeCount ?? this.volumeCount,
    autoAdvance: autoAdvance ?? this.autoAdvance,
    easternDigits: easternDigits ?? this.easternDigits,
    seniorMode: seniorMode ?? this.seniorMode,
    bounds: bounds ?? this.bounds,
    reminders: reminders ?? this.reminders,
    onboarded: onboarded ?? this.onboarded,
    soundSetup: soundSetup ?? this.soundSetup,
    autostartSeen: autostartSeen ?? this.autostartSeen,
    secondsPerWord: secondsPerWord ?? this.secondsPerWord,
    language: language ?? this.language,
    showTranslation: showTranslation ?? this.showTranslation,
    showTransliteration: showTransliteration ?? this.showTransliteration,
    prayer: prayer ?? this.prayer,
    hijriAdjustment: hijriAdjustment ?? this.hijriAdjustment,
    seasons: seasons ?? this.seasons,
    hijriChosen: hijriAdjustment != null || hijriChosen,
    instantNews: instantNews ?? this.instantNews,
    instantNewsAsked: instantNews != null || instantNewsAsked,
    welcome: welcome ?? this.welcome,
    nudges: nudges ?? this.nudges,
    muted: muted ?? this.muted,
    nudgeOfferDone: nudgeOfferDone ?? this.nudgeOfferDone,
    prayerAlerts: prayerAlerts ?? this.prayerAlerts,
    offerSeen: offerSeen ?? this.offerSeen,
    blockedNoticeDone: blockedNoticeDone ?? this.blockedNoticeDone,
    onTimeNoticeDone: onTimeNoticeDone ?? this.onTimeNoticeDone,
    share: share ?? this.share,
    pictures: pictures ?? this.pictures,
    sendOffer: sendOffer ?? this.sendOffer,
    appOffer: appOffer ?? this.appOffer,
    shareStats: shareStats ?? this.shareStats,
    noticeDay: noticeDay ?? this.noticeDay,
    message: message ?? this.message,
    libraryNews: libraryNews ?? this.libraryNews,
    pinned: pinned ?? this.pinned,
    popup: popup ?? this.popup,
    lockCard: lockCard ?? this.lockCard,
    afterPrayer: afterPrayer ?? this.afterPrayer,
    myWirdReminder: myWirdReminder ?? this.myWirdReminder,
    memorizeReminder: memorizeReminder ?? this.memorizeReminder,
    khatmaReminder: khatmaReminder ?? this.khatmaReminder,
    quranReminder: quranReminder ?? this.quranReminder,
    voice: voice ?? this.voice,
  );

  /// English readers get the translation without having to look for it.
  AppSettings inLanguage(AppLanguage language) => copyWith(
    language: language,
    showTranslation: language == AppLanguage.english,
  );

  /// The prayer alerts cannot outlive the city they are worked out from.
  AppSettings withoutCity() =>
      AppSettings.fromJson(toJson()..remove('prayer'))
          .copyWith(prayerAlerts: prayerAlerts.copyWith(enabled: false));

  Map<String, dynamic> toJson() => {
    'fontSize': fontSize,
    'quranFontSize': quranFontSize,
    'quranLayout': quranLayout.name,
    'theme': themeMode.name,
    'haptics': haptics,
    'volumeCount': volumeCount,
    'autoAdvance': autoAdvance,
    'easternDigits': easternDigits,
    'seniorMode': seniorMode,
    'morningStart': bounds.morning,
    'eveningStart': bounds.evening,
    'sleepStart': bounds.sleep,
    'reminders': {
      for (final MapEntry(key: kind, value: setting) in reminders.entries)
        kind.category: setting.toJson(),
    },
    'onboarded': onboarded,
    'soundSetup': soundSetup.name,
    'autostartSeen': autostartSeen,
    'secondsPerWord': secondsPerWord,
    'language': language.code,
    'showTranslation': showTranslation,
    'showTransliteration': showTransliteration,
    'prayer': prayer?.toJson(),
    'hijriAdjustment': hijriAdjustment,
    'seasons': seasons.toJson(),
    'hijriChosen': hijriChosen,
    'instantNews': instantNews,
    'instantNewsAsked': instantNewsAsked,
    'welcome': welcome.name,
    'nudges': nudges.toJson(),
    'muted': muted,
    'nudgeOfferDone': nudgeOfferDone,
    'prayerAlerts': prayerAlerts.toJson(),
    'remindersAsked': offerSeen,
    'blockedNoticeDone': blockedNoticeDone,
    'onTimeNoticeDone': onTimeNoticeDone,
    'share': share.toJson(),
    'pictures': pictures.toJson(),
    'sendOffer': sendOffer.toJson(),
    'appOffer': appOffer.toJson(),
    'shareStats': shareStats.toJson(),
    'noticeDay': noticeDay,
    'message': message.toJson(),
    'libraryNews': libraryNews,
    'pinned': pinned,
    'popup': popup,
    'lockCard': lockCard,
    'afterPrayer': afterPrayer.toJson(),
    'myWirdReminder': myWirdReminder.toJson(),
    'memorizeReminder': memorizeReminder.toJson(),
    'khatmaReminder': khatmaReminder.toJson(),
    'quranReminder': quranReminder.toJson(),
    'voice': voice.toJson(),
  };

  static const storageKey = 'settings';

  static Future<AppSettings> load(AppDatabase db) async {
    final stored = await db.readValue(storageKey);
    if (stored == null) return newInstall();
    try {
      return AppSettings.fromJson(jsonDecode(stored) as Map<String, dynamic>);
    } on Object {
      return const AppSettings();
    }
  }
}

/// Until 1.5.1 the key was `themeMode`, and it said "dark" for everyone who had
/// never chosen a theme. That one gives way to the light default.
ThemeMode _themeMode(Map<String, dynamic> json, ThemeMode fallback) {
  final names = ThemeMode.values.asNameMap();
  if (json.containsKey('theme')) return names[json['theme']] ?? fallback;
  // Older still: no key, and the app followed the system.
  if (!json.containsKey('themeMode')) return ThemeMode.system;
  final old = names[json['themeMode']];
  return old == null || old == ThemeMode.dark ? fallback : old;
}

/// Read once in main(), before the first frame.
final initialSettingsProvider = Provider<AppSettings>(
  (ref) => const AppSettings(),
);

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(initialSettingsProvider);

  Future<void> change(AppSettings Function(AppSettings) edit) async {
    final before = state;
    final after = state = edit(before);
    final sync = ref.read(syncProvider);
    await ref
        .read(databaseProvider)
        .writeValue(AppSettings.storageKey, jsonEncode(after.toJson()));
    // Only after the write: the sync reads the settings from the database.
    if (!identical(before.reminders, after.reminders) ||
        !identical(before.bounds, after.bounds) ||
        !identical(before.prayer, after.prayer) ||
        !identical(before.nudges, after.nudges) ||
        !identical(before.prayerAlerts, after.prayerAlerts) ||
        !identical(before.pictures, after.pictures) ||
        !identical(before.message, after.message) ||
        !identical(before.afterPrayer, after.afterPrayer) ||
        !identical(before.myWirdReminder, after.myWirdReminder) ||
        !identical(before.memorizeReminder, after.memorizeReminder) ||
        !identical(before.khatmaReminder, after.khatmaReminder) ||
        !identical(before.quranReminder, after.quranReminder) ||
        before.voice != after.voice ||
        !identical(before.seasons, after.seasons) ||
        before.hijriAdjustment != after.hijriAdjustment ||
        before.hijriChosen != after.hijriChosen ||
        before.muted != after.muted ||
        before.onboarded != after.onboarded ||
        before.pinned != after.pinned ||
        before.popup != after.popup ||
        before.lockCard != after.lockCard ||
        before.language != after.language ||
        before.easternDigits != after.easternDigits) {
      await sync();
    }
  }

  Future<void> reload() async {
    state = await AppSettings.load(ref.read(databaseProvider));
  }
}
