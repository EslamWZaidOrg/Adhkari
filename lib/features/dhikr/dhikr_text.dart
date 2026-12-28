import 'dart:math';

import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/content.dart';
import 'package:material_ui/material_ui.dart';

const double dhikrLineHeight = 1.9;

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
  const DhikrText(this.dhikr, {required this.fontSize, super.key});

  final Dhikr dhikr;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final style = dhikrStyle(context, dhikr, fontSize);
    final scaler = dhikrScaler(context, fontSize);
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;
    final before = dhikr.textBefore;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (before != null)
          Text(
            before,
            textAlign: TextAlign.center,
            textScaler: scaler,
            style: TextStyle(
              fontFamily: AppFonts.dhikr,
              fontSize: fontSize * 0.8,
              height: dhikrLineHeight,
              color: secondary,
            ),
          ),
        if (dhikr.isQuran)
          Text.rich(
            TextSpan(children: _verses(secondary)),
            textAlign: TextAlign.center,
            textScaler: scaler,
            style: style,
          )
        else
          Text(
            dhikr.text,
            textAlign: TextAlign.center,
            textScaler: scaler,
            style: style,
          ),
      ],
    );
  }

  List<InlineSpan> _verses(Color numberColor) {
    final numbers = [
      for (final ref in dhikr.quranRefs)
        for (var aya = ref.from; aya <= ref.to; aya++) aya,
    ];
    final verses = dhikr.text.split('\n');
    return [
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
    ];
  }
}
