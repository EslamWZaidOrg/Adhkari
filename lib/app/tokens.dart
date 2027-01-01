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

  /// The emerald look of the shared picture, and only of it.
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

  /// The white look of the shared picture, and only of it.
  static const sharePlain = AppColors(
    background: Color(0xFFFFFFFF),
    backgroundAlt: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    elevated: Color(0xFFFFFFFF),
    gold: Color(0xFF6F5016),
    goldBright: Color(0xFFB08436),
    text: Color(0xFF14181D),
    textSecondary: Color(0xFF4F5660),
    textMuted: Color(0xFF8A8F96),
    border: Color(0xFFE6E1D6),
    onGold: Color(0xFFFFFFFF),
    shadow: Color(0x3D000000),
  );

  /// The maroon look of the shared picture, and only of it.
  static const shareMaroon = AppColors(
    background: Color(0xFF270A11),
    backgroundAlt: Color(0xFF33101A),
    surface: Color(0xFF33101A),
    elevated: Color(0xFF3D1520),
    gold: Color(0xFFE2B878),
    goldBright: Color(0xFFEFCB93),
    text: Color(0xFFF8EFE6),
    textSecondary: Color(0xFFD9C0BA),
    textMuted: Color(0xFF94726F),
    border: Color(0xFF5F2B36),
    onGold: Color(0xFF270A11),
    shadow: Color(0x3D000000),
  );

  /// The dusk blue look of the shared picture, and only of it.
  static const shareDusk = AppColors(
    background: Color(0xFF152340),
    backgroundAlt: Color(0xFF1C2E52),
    surface: Color(0xFF1C2E52),
    elevated: Color(0xFF213760),
    gold: Color(0xFFE9C48A),
    goldBright: Color(0xFFF4D7A2),
    text: Color(0xFFF4F2EC),
    textSecondary: Color(0xFFC0CADF),
    textMuted: Color(0xFF7886A5),
    border: Color(0xFF3A4E7A),
    onGold: Color(0xFF152340),
    shadow: Color(0x3D000000),
  );

  /// The sand look of the shared picture, and only of it.
  static const shareSand = AppColors(
    background: Color(0xFFE9DCC1),
    backgroundAlt: Color(0xFFF2E9D4),
    surface: Color(0xFFF2E9D4),
    elevated: Color(0xFFF4ECDA),
    gold: Color(0xFF694610),
    goldBright: Color(0xFF9A6E28),
    text: Color(0xFF2A1F12),
    textSecondary: Color(0xFF55452E),
    textMuted: Color(0xFF8E7B5C),
    border: Color(0xFFCFBC96),
    onGold: Color(0xFFFFFFFF),
    shadow: Color(0x3D000000),
  );

  /// The sage look of the shared picture, and only of it.
  static const shareSage = AppColors(
    background: Color(0xFFE4EDE3),
    backgroundAlt: Color(0xFFF6FAF4),
    surface: Color(0xFFF6FAF4),
    elevated: Color(0xFFF8FBF6),
    gold: Color(0xFF2F5D45),
    goldBright: Color(0xFF6A957A),
    text: Color(0xFF17261E),
    textSecondary: Color(0xFF47584E),
    textMuted: Color(0xFF7D8F83),
    border: Color(0xFFC3D3C4),
    onGold: Color(0xFFFFFFFF),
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
  static const double screenMargin = 16;
  static const double minTouchTarget = 48;

  /// Inside a card.
  static const double card = 12;

  /// Between two cards.
  static const double gap = 10;

  /// Before a section with its own title.
  static const double section = 16;
}

abstract final class AppRadius {
  /// Chips and icon tiles.
  static const double small = 12;

  /// Buttons and inputs.
  static const double medium = 18;

  /// Cards.
  static const double large = 20;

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

/// The colors of the Quran bookmarks beside the gold one, for each theme. Each
/// bookmark also says its color by name.
abstract final class QuranMarkColors {
  static const green = Color(0xFF2E6B45);
  static const greenDark = Color(0xFF85C7A0);
  static const blue = Color(0xFF2D5C8F);
  static const blueDark = Color(0xFF8DB8EB);
  static const rose = Color(0xFF9C3D5E);
  static const roseDark = Color(0xFFE89AB6);
}

/// A QR code is dark on white in both themes: many cameras read nothing else.
abstract final class QrColors {
  static const ink = Color(0xFF10151C);
  static const paper = Color(0xFFFFFFFF);
}

/// The calm backgrounds of the card of the wird of this hour, one for each time
/// of day. A test keeps the text on them readable.
extension AppDayGradients on AppColors {
  bool get _dark => background.computeLuminance() < 0.2;

  LinearGradient get morningGradient =>
      _day(const Color(0xFFFCEFD0), const Color(0xFF3A2F1F));

  LinearGradient get eveningGradient =>
      _day(const Color(0xFFF8E3D4), const Color(0xFF3A272A));

  LinearGradient get nightGradient =>
      _day(const Color(0xFFE2E8F4), const Color(0xFF1F2D4A));

  LinearGradient _day(Color light, Color dark) => LinearGradient(
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
    colors: [_dark ? dark : light, surface],
  );
}
