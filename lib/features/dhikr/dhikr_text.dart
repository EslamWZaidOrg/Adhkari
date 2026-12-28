import 'dart:math';

import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/gold_divider.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/documentation_sheet.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const double dhikrLineHeight = 1.9;

/// Above this many words a text reads better from a straight edge than
/// centered.
const int longDhikrWords = 40;

/// Verses use a dedicated font that has every Quranic mark.
TextStyle dhikrStyle(BuildContext context, Dhikr dhikr, double fontSize) =>
    TextStyle(
      fontFamily: dhikr.isQuran ? AppFonts.quran : AppFonts.dhikr,
      fontSize: fontSize,
      height: dhikr.isQuran ? 2.2 : dhikrLineHeight,
      color: Theme.of(context).colorScheme.onSurface,
    );

/// Limits the product of the app's font size and the system scale: beyond this
/// a single word no longer fits on a phone.
TextScaler dhikrScaler(BuildContext context, double fontSize) {
  final scaled = MediaQuery.textScalerOf(context).scale(fontSize);
  return TextScaler.linear(min(scaled, max(64.0, fontSize)) / fontSize);
}

/// The dhikr exactly as stored. Verses get their number as a separate sign.
class DhikrText extends StatelessWidget {
  const DhikrText(this.dhikr, {required this.fontSize, this.align, super.key});

  final Dhikr dhikr;
  final double fontSize;

  /// Replaces the alignment that follows the length of the text.
  final TextAlign? align;

  @override
  Widget build(BuildContext context) {
    final style = dhikrStyle(context, dhikr, fontSize);
    final scaler = dhikrScaler(context, fontSize);
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;
    final before = dhikr.textBefore;
    final align =
        this.align ??
        (dhikr.words.length > longDhikrWords
            ? TextAlign.start
            : TextAlign.center);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (before != null)
            Text(
              before,
              textAlign: this.align ?? TextAlign.center,
              textScaler: scaler,
              style: TextStyle(
                fontFamily: AppFonts.dhikr,
                fontSize: fontSize * 0.8,
                height: dhikrLineHeight,
                color: secondary,
              ),
            ),
          if (before != null) const SizedBox(height: AppSpacing.unit),
          Text.rich(
            dhikrSpan(dhikr, numberColor: context.colors.gold),
            textAlign: align,
            textScaler: scaler,
            style: style,
          ),
        ],
      ),
    );
  }
}

/// The dhikr exactly as stored, with the number of every verse as a sign in
/// [numberColor]. The screen and the shared image draw the same spans.
TextSpan dhikrSpan(Dhikr dhikr, {required Color numberColor}) {
  if (!dhikr.isQuran) return TextSpan(text: dhikr.text);
  final numbers = [
    for (final ref in dhikr.quranRefs)
      for (var aya = ref.from; aya <= ref.to; aya++) aya,
  ];
  final verses = dhikr.text.split('\n');
  return TextSpan(
    children: [
      for (final (i, verse) in verses.indexed) ...[
        TextSpan(text: verse),
        // End-of-verse sign, which encloses the digits after it.
        TextSpan(
          text:
              ' \u06DD${formatNumber(numbers[i], eastern: true)}'
              '${i == verses.length - 1 ? '' : ' '}',
          style: TextStyle(color: numberColor),
        ),
      ],
    ],
  );
}

/// The transliteration and the English meaning, for those who switched them on.
class DhikrTranslation extends ConsumerWidget {
  const DhikrTranslation(this.dhikr, {super.key});

  final Dhikr dhikr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final english = dhikr.english;
    final theme = Theme.of(context);
    final transliteration = settings.showTransliteration
        ? english?.transliteration
        : null;
    if (!settings.showTranslation && transliteration == null) {
      return const SizedBox.shrink();
    }

    // Grows with the chosen reading size, but stays below the Arabic.
    final fontSize = settings.readingFontSize * 0.65;
    Widget line(String text, {bool amiri = false}) => Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit * 2),
      child: Text(
        text,
        textAlign: TextAlign.center,
        textDirection: isArabic(text) ? null : TextDirection.ltr,
        textScaler: dhikrScaler(context, fontSize),
        style: theme.textTheme.bodyLarge?.copyWith(
          fontFamily: amiri ? AppFonts.dhikr : null,
          fontSize: fontSize,
          height: 1.6,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
    return Column(
      children: [
        const SizedBox(height: AppSpacing.unit * 2),
        const GoldDivider(),
        if (transliteration != null) line(transliteration, amiri: true),
        if (settings.showTranslation)
          line(
            english?.text ?? AppLocalizations.of(context).translationMissing,
            amiri: english?.text == null,
          ),
        if (dhikr.reviewed && english != null && !english.reviewed) ...const [
          SizedBox(height: AppSpacing.unit),
          UnreviewedBadge(),
        ],
      ],
    );
  }
}
