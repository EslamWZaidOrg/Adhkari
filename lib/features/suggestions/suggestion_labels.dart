import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/suggestions/suggestion_pool.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';

extension SuggestionLabels on AppLocalizations {
  String kindName(Dhikr dhikr) => switch (suggestionTypeOf(dhikr)) {
    SuggestionType.quranDua => kindQuranDua,
    SuggestionType.dua => kindDua,
    SuggestionType.dhikr => kindDhikr,
    SuggestionType.hadith => kindHadith,
  };

  /// The title of the daily notification that asks to share [dhikr]. The words
  /// change with the [day], so that it does not say the same every evening.
  String shareCall(Dhikr dhikr, int day) {
    final (one, two) = switch (suggestionTypeOf(dhikr)) {
      SuggestionType.quranDua => (shareCallQuranDua, shareCallQuranDua2),
      SuggestionType.dua => (shareCallDua, shareCallDua2),
      SuggestionType.dhikr => (shareCallDhikr, shareCallDhikr2),
      SuggestionType.hadith => (shareCallHadith, shareCallHadith2),
    };
    return switch (day % 3) {
      0 => one,
      1 => two,
      _ => msgShareCall,
    };
  }

  String welcomeModeName(WelcomeMode mode) => switch (mode) {
    WelcomeMode.always => welcomeAlways,
    WelcomeMode.daily => welcomeDaily,
    WelcomeMode.off => welcomeOff,
  };

  /// The choices of the types of the notifications.
  String suggestionTypeName(SuggestionType type) => switch (type) {
    SuggestionType.quranDua => chapterQuranDuas,
    SuggestionType.dua => typeDuas,
    SuggestionType.dhikr => typeAdhkar,
    SuggestionType.hadith => chapterHadiths,
  };
}

/// The stated virtue of [dhikr], in the language of the app when it has one.
String? virtueOf(Dhikr dhikr, AppSettings settings) {
  final english = settings.language == AppLanguage.english
      ? dhikr.english
      : null;
  return english?.virtue ?? dhikr.shownVirtue;
}
