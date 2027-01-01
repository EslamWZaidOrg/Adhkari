import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/hijri.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:intl/intl.dart';

extension AppLabels on AppLocalizations {
  String wirdName(WirdKind kind) => switch (kind) {
    WirdKind.morning => wirdMorning,
    WirdKind.evening => wirdEvening,
    WirdKind.sleep => wirdSleep,
    WirdKind.waking => wirdWaking,
    WirdKind.afterPrayer => wirdAfterPrayer,
  };

  /// The name of a wird under its ring, where "today's adhkar" goes without
  /// saying.
  String wirdShortName(WirdKind kind) => switch (kind) {
    WirdKind.morning => wirdShortMorning,
    WirdKind.evening => wirdShortEvening,
    WirdKind.sleep => wirdShortSleep,
    WirdKind.waking => wirdShortWaking,
    WirdKind.afterPrayer => wirdShortAfterPrayer,
  };

  String chapterName(Chapter chapter) => switch (chapter) {
    Chapter.best => chapterBest,
    Chapter.places => chapterPlaces,
    Chapter.adhan => chapterAdhan,
    Chapter.prayer => chapterPrayer,
    Chapter.food => chapterFood,
    Chapter.travel => chapterTravel,
    Chapter.hajj => chapterHajj,
    Chapter.nature => chapterNature,
    Chapter.distress => chapterDistress,
    Chapter.illness => chapterIllness,
    Chapter.funeral => chapterFuneral,
    Chapter.life => chapterLife,
    Chapter.duas => chapterDuas,
    Chapter.quranDuas => chapterQuranDuas,
    Chapter.istighfar => chapterIstighfar,
    Chapter.dhikr => chapterDhikr,
    Chapter.hadiths => chapterHadiths,
  };

  /// The verses of [ref], saying so when only a part of them is shown.
  String verseReference(QuranRef ref, String Function(int) number) {
    final verses = ref.from == ref.to
        ? verseRef(ref.surahName, number(ref.from))
        : verseRangeRef(ref.surahName, number(ref.from), number(ref.to));
    return ref.isPart ? '$verses\u00A0· $verseExcerpt' : verses;
  }

  /// The number of records of [chapter]: hadiths are not called adhkar.
  String chapterSize(Chapter chapter, int count, AppSettings settings) =>
      chapter == Chapter.hadiths
      ? hadithCount(count, settings.number(count))
      : wirdSize(settings.number(count));

  /// When [dhikr] is said, in the language of the app.
  /// How many times a dhikr is said, in words for one and two.
  String timesOf(int repeat, AppSettings settings) =>
      times(repeat, settings.number(repeat));

  String? occasionOf(Dhikr dhikr) => localeName == 'ar'
      ? dhikr.occasion
      : dhikr.english?.occasion ?? dhikr.occasion;

  /// Formats minutes after midnight as a 12-hour time.
  String clockTime(int minute, AppSettings settings) {
    final hour = minute ~/ 60;
    final rest = (minute % 60).toString().padLeft(2, '0');
    final text = '${(hour + 11) % 12 + 1}:$rest';
    return '${_digits(text, settings)} ${hour < 12 ? am : pm}';
  }

  /// The local time of day of [time].
  String timeOf(DateTime time, AppSettings settings) =>
      clockTime(time.hour * 60 + time.minute, settings);

  String prayerName(PrayerTime prayer) => switch (prayer) {
    PrayerTime.fajr => prayerFajr,
    PrayerTime.sunrise => prayerSunrise,
    PrayerTime.dhuhr => prayerDhuhr,
    PrayerTime.asr => prayerAsr,
    PrayerTime.maghrib => prayerMaghrib,
    PrayerTime.isha => prayerIsha,
  };

  String hijriMonthName(int month) => [
    hijriMonth1,
    hijriMonth2,
    hijriMonth3,
    hijriMonth4,
    hijriMonth5,
    hijriMonth6,
    hijriMonth7,
    hijriMonth8,
    hijriMonth9,
    hijriMonth10,
    hijriMonth11,
    hijriMonth12,
  ][month - 1];

  /// The Hijri date of the calendar day of [date], with the correction in force
  /// ([shift]; without it the user's own).
  String hijriDate(
    DateTime date,
    AppSettings settings, [
    int Function(DateTime date)? shift,
  ]) {
    final hijri = hijriDateOf(
      date,
      adjustment: shift?.call(date) ?? settings.hijriAdjustment,
    );
    return _digits(
      hijriDateLabel(
        '${hijri.day}',
        hijriMonthName(hijri.month),
        '${hijri.year}',
      ),
      settings,
    );
  }

  String cityName(City city) {
    final name = localeName == 'ar' ? city.nameAr : city.name;
    // Where the phone was read, the city is only the nearest one.
    return city.located ? locHereNear(name) : name;
  }

  String date(
    DateTime date,
    AppSettings settings, {
    String format = 'd MMMM',
  }) => _digits(
    DateFormat(format, localeName == 'ar' ? 'ar_EG' : localeName).format(date),
    settings,
  );
}

/// Rewrites all digits in the style chosen in the settings.
String _digits(String text, AppSettings settings) {
  final base = settings.usesEasternDigits ? 0x660 : 0x30;
  return String.fromCharCodes(
    text.codeUnits.map((c) {
      if (c >= 0x30 && c <= 0x39) return c - 0x30 + base;
      if (c >= 0x660 && c <= 0x669) return c - 0x660 + base;
      return c;
    }),
  );
}
