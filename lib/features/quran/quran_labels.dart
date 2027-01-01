import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The colors of a bookmark. Each has a name, so that no meaning hangs on the
/// color alone. The order is stored: add new ones at the end.
enum BookmarkColor {
  gold,
  green,
  blue,
  rose;

  static BookmarkColor at(int index) => values[index.clamp(0, 3)];

  Color of(BuildContext context) {
    final light = Theme.of(context).brightness == Brightness.light;
    return switch (this) {
      gold => context.colors.gold,
      green => light ? QuranMarkColors.green : QuranMarkColors.greenDark,
      blue => light ? QuranMarkColors.blue : QuranMarkColors.blueDark,
      rose => light ? QuranMarkColors.rose : QuranMarkColors.roseDark,
    };
  }

  String label(AppLocalizations l10n) => switch (this) {
    gold => l10n.quranColorGold,
    green => l10n.quranColorGreen,
    blue => l10n.quranColorBlue,
    rose => l10n.quranColorRose,
  };
}

/// The name of a surah in the language of the app. The Latin names come with
/// Tanzil's metadata.
String surahTitle(AppSettings settings, String name, String? latinName) =>
    settings.language == AppLanguage.english ? latinName ?? name : name;

extension QuranLabels on AppLocalizations {
  /// "Surah x · verse n".
  String placeOf(
    AppSettings settings,
    String name,
    String? latinName,
    int ayah,
  ) => quranPlace(surahTitle(settings, name, latinName), settings.number(ayah));

  String verseIn(AppSettings settings, QuranText quran, VerseRef ref) {
    final surah = quran.surah(ref.surah);
    return placeOf(settings, surah.name, surah.latinName, ref.ayah);
  }

  /// The hizb, or the quarter of it, that starts at [quarter], from 1 to 240.
  String hizbQuarter(AppSettings settings, int quarter) {
    final hizb = settings.number((quarter - 1) ~/ 4 + 1);
    return switch ((quarter - 1) % 4) {
      0 => quranHizb(hizb),
      1 => quranHizbQuarter(hizb),
      2 => quranHizbHalf(hizb),
      _ => quranHizbThreeQuarters(hizb),
    };
  }
}
