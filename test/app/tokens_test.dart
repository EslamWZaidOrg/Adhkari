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
  const palettes = {'light': AppPalette.light, 'dark': AppPalette.dark};

  for (final MapEntry(key: name, value: palette) in palettes.entries) {
    test('$name palette meets 4.5:1 for every text pair', () {
      final foregrounds = [
        palette.text,
        palette.textSecondary,
        ...palette.accents.values,
      ];
      for (final color in foregrounds) {
        for (final base in [palette.background, palette.surface]) {
          expect(
            contrast(color, base),
            greaterThanOrEqualTo(4.5),
            reason: '$color on $base',
          );
        }
      }
      for (final accent in palette.accents.values) {
        expect(
          contrast(palette.onAccent, accent),
          greaterThanOrEqualTo(4.5),
          reason: 'button text on $accent',
        );
      }
    });

    test('$name palette has an accent for every part of the day', () {
      expect(palette.accents.keys, containsAll(DayLight.values));
    });
  }
}
