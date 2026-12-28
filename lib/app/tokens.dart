import 'package:flutter/painting.dart';

/// The part of the day whose light sets the single accent color on screen.
enum DayLight { morning, day, afternoon, evening, night }

/// Colors from docs/SPEC.md section 5. Do not hard-code colors elsewhere.
class AppPalette {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.text,
    required this.textSecondary,
    required this.onAccent,
    required this.accents,
  });

  final Color background;
  final Color surface;
  final Color text;
  final Color textSecondary;
  final Color onAccent;
  final Map<DayLight, Color> accents;

  static const light = AppPalette(
    background: Color(0xFFF4F6F8),
    surface: Color(0xFFFFFFFF),
    text: Color(0xFF17212B),
    textSecondary: Color(0xFF55616E),
    onAccent: Color(0xFFFFFFFF),
    accents: {
      DayLight.morning: Color(0xFFA8432F),
      DayLight.day: Color(0xFF1F6177),
      DayLight.afternoon: Color(0xFF8A4B12),
      DayLight.evening: Color(0xFF5A3E85),
      DayLight.night: Color(0xFF2F4A8A),
    },
  );

  static const dark = AppPalette(
    background: Color(0xFF0F151C),
    surface: Color(0xFF19222C),
    text: Color(0xFFE9EEF3),
    textSecondary: Color(0xFF9DABB8),
    onAccent: Color(0xFF0F151C),
    accents: {
      DayLight.morning: Color(0xFFF2A08C),
      DayLight.day: Color(0xFF7CC4DB),
      DayLight.afternoon: Color(0xFFEDB06A),
      DayLight.evening: Color(0xFFBFA3EA),
      DayLight.night: Color(0xFF9DB4F0),
    },
  );
}

abstract final class AppSpacing {
  static const double unit = 8;
  static const double screenMargin = 20;
  static const double minTouchTarget = 48;
}

abstract final class AppMotion {
  static const Duration standard = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 250);
}

abstract final class AppFonts {
  static const String ui = 'IBMPlexSansArabic';
  static const String dhikr = 'Amiri';
  static const String quran = 'AmiriQuran';
}
