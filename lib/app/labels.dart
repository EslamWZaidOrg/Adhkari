import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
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

  String chapterName(Chapter chapter) => switch (chapter) {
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
    Chapter.dhikr => chapterDhikr,
  };

  /// When [dhikr] is said, in the language of the app.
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

  String cityName(City city) => localeName == 'ar' ? city.nameAr : city.name;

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
