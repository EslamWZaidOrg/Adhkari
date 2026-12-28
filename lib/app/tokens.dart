import 'package:material_ui/material_ui.dart';

/// The palette of docs/DESIGN.md. Do not hard-code colors elsewhere; read them
/// with `context.colors`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.backgroundAlt,
    required this.surface,
    required this.elevated,
    required this.gold,
    required this.goldBright,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
    required this.border,
    required this.onGold,
    required this.shadow,
  });

  final Color background;
  final Color backgroundAlt;
  final Color surface;
  final Color elevated;

  /// Actions, the active state and gold text.
  final Color gold;

  /// Highlights and ornament.
  final Color goldBright;
  final Color text;
  final Color textSecondary;

  /// Icons, dividers and disabled things. Never text that must be read.
  final Color textMuted;
  final Color border;
  final Color onGold;

  /// The color of [softShadow].
  final Color shadow;

  static const dark = AppColors(
    background: Color(0xFF10151C),
    backgroundAlt: Color(0xFF171E27),
    surface: Color(0xFF171E27),
    elevated: Color(0xFF202832),
    gold: Color(0xFFD5AD70),
    goldBright: Color(0xFFE9C58D),
    text: Color(0xFFF5F1E9),
    textSecondary: Color(0xFFA5A6AA),
    textMuted: Color(0xFF747C86),
    border: Color(0xFF303640),
    onGold: Color(0xFF10151C),
    shadow: Color(0x3D000000),
  );

  static const light = AppColors(
    background: Color(0xFFF7F3EB),
    backgroundAlt: Color(0xFFEFE9DD),
    surface: Color(0xFFFFFDF8),
    elevated: Color(0xFFFFFFFF),
    gold: Color(0xFF7A5718),
    goldBright: Color(0xFFB08436),
    text: Color(0xFF1B222B),
    textSecondary: Color(0xFF575D66),
    textMuted: Color(0xFF8A8F96),
    border: Color(0xFFE2D9C8),
    onGold: Color(0xFFFFFFFF),
    shadow: Color(0x145C4016),
  );

  /// The second dark look of the shared picture, and only of it.
  static const shareEmerald = AppColors(
    background: Color(0xFF081311),
    backgroundAlt: Color(0xFF10231F),
    surface: Color(0xFF10231F),
    elevated: Color(0xFF17302A),
    gold: Color(0xFFD5AD70),
    goldBright: Color(0xFFE9C58D),
    text: Color(0xFFF5F1E9),
    textSecondary: Color(0xFFB4BDB6),
    textMuted: Color(0xFF758780),
    border: Color(0xFF2B433C),
    onGold: Color(0xFF081311),
    shadow: Color(0x3D000000),
  );

  /// For the hero card only.
  LinearGradient get heroGradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [elevated, surface],
  );

  /// For ornament strokes and progress.
  LinearGradient get goldGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [goldBright, gold],
  );

  /// For the hero card and the counter only.
  List<BoxShadow> get softShadow => [
    BoxShadow(color: shadow, blurRadius: 24, offset: const Offset(0, 8)),
  ];

  @override
  AppColors copyWith({
    Color? background,
    Color? backgroundAlt,
    Color? surface,
    Color? elevated,
    Color? gold,
    Color? goldBright,
    Color? text,
    Color? textSecondary,
    Color? textMuted,
    Color? border,
    Color? onGold,
    Color? shadow,
  }) => AppColors(
    background: background ?? this.background,
    backgroundAlt: backgroundAlt ?? this.backgroundAlt,
    surface: surface ?? this.surface,
    elevated: elevated ?? this.elevated,
    gold: gold ?? this.gold,
    goldBright: goldBright ?? this.goldBright,
    text: text ?? this.text,
    textSecondary: textSecondary ?? this.textSecondary,
    textMuted: textMuted ?? this.textMuted,
    border: border ?? this.border,
    onGold: onGold ?? this.onGold,
    shadow: shadow ?? this.shadow,
  );

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      background: mix(background, other.background),
      backgroundAlt: mix(backgroundAlt, other.backgroundAlt),
      surface: mix(surface, other.surface),
      elevated: mix(elevated, other.elevated),
      gold: mix(gold, other.gold),
      goldBright: mix(goldBright, other.goldBright),
      text: mix(text, other.text),
      textSecondary: mix(textSecondary, other.textSecondary),
      textMuted: mix(textMuted, other.textMuted),
      border: mix(border, other.border),
      onGold: mix(onGold, other.onGold),
      shadow: mix(shadow, other.shadow),
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get colors {
    final theme = Theme.of(this);
    return theme.extension<AppColors>() ??
        (theme.brightness == Brightness.dark
            ? AppColors.dark
            : AppColors.light);
  }
}

abstract final class AppSpacing {
  static const double unit = 8;
  static const double screenMargin = 20;
  static const double minTouchTarget = 48;
}

abstract final class AppRadius {
  /// Chips and icon tiles.
  static const double small = 12;

  /// Buttons and inputs.
  static const double medium = 18;

  /// Cards.
  static const double large = 24;

  /// Bottom sheets.
  static const double sheet = 28;
}

abstract final class AppIconSize {
  static const double inline = 20;
  static const double normal = 24;
  static const double feature = 32;
}

abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 120);
  static const Duration standard = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 250);
  static const Curve curve = Curves.easeOutCubic;
}

abstract final class AppFonts {
  static const String ui = 'IBMPlexSansArabic';
  static const String dhikr = 'Amiri';
  static const String quran = 'AmiriQuran';
}
