import 'dart:math';

import 'package:adhkari/app/tokens.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

void main() {
  const palettes = {'light': AppColors.light, 'dark': AppColors.dark};

  for (final MapEntry(key: name, value: colors) in palettes.entries) {
    test('$name palette meets 4.5:1 for every text pair', () {
      final bases = {
        'background': colors.background,
        'backgroundAlt': colors.backgroundAlt,
        'surface': colors.surface,
        'elevated': colors.elevated,
      };
      for (final (label, color) in [
        ('text', colors.text),
        ('textSecondary', colors.textSecondary),
        ('gold', colors.gold),
      ]) {
        for (final MapEntry(key: base, value: background) in bases.entries) {
          expect(
            contrast(color, background),
            greaterThanOrEqualTo(4.5),
            reason: '$label on $base',
          );
        }
      }
      expect(
        contrast(colors.onGold, colors.gold),
        greaterThanOrEqualTo(4.5),
        reason: 'button text on gold',
      );
    });

    test('$name palette keeps gold text readable on its own tint', () {
      // The selected tab, chips and icon tiles.
      for (final base in [colors.surface, colors.elevated]) {
        final tint = Color.alphaBlend(
          colors.gold.withValues(alpha: 0.14),
          base,
        );
        for (final color in [colors.text, colors.gold]) {
          expect(contrast(color, tint), greaterThanOrEqualTo(4.5));
        }
      }
    });
  }
}
