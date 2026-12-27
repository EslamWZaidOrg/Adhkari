import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

ThemeData buildAppTheme(Brightness brightness, DayLight dayLight) {
  final palette = brightness == Brightness.light
      ? AppPalette.light
      : AppPalette.dark;
  final accent = palette.accents[dayLight]!;

  final scheme = ColorScheme.fromSeed(seedColor: accent, brightness: brightness)
      .copyWith(
        primary: accent,
        onPrimary: palette.onAccent,
        secondary: accent,
        onSecondary: palette.onAccent,
        surface: palette.surface,
        onSurface: palette.text,
        onSurfaceVariant: palette.textSecondary,
        surfaceTint: palette.surface,
      );

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.background,
    fontFamily: AppFonts.ui,
    appBarTheme: AppBarTheme(
      backgroundColor: palette.background,
      foregroundColor: palette.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: AppSpacing.screenMargin,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: palette.surface,
      elevation: 0,
      indicatorColor: accent,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? palette.onAccent
              : palette.textSecondary,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: AppFonts.ui,
          fontSize: 13,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? accent : palette.textSecondary,
        );
      }),
    ),
  );
}
