import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Status and navigation bar icons that are readable on [brightness].
SystemUiOverlayStyle systemOverlayStyle(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors = dark ? AppColors.dark : AppColors.light;
  final icons = dark ? Brightness.light : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: const Color(0x00000000),
    statusBarIconBrightness: icons,
    // iOS describes the background, not the icons.
    statusBarBrightness: brightness,
    // The floating dock and every screen end in the background color.
    systemNavigationBarColor: colors.background,
    systemNavigationBarDividerColor: colors.background,
    systemNavigationBarIconBrightness: icons,
  );
}

ThemeData buildAppTheme(Brightness brightness, {bool largeControls = false}) {
  final c = brightness == Brightness.light ? AppColors.light : AppColors.dark;
  final goldTint = Color.alphaBlend(c.gold.withValues(alpha: 0.14), c.surface);

  final scheme = ColorScheme.fromSeed(seedColor: c.gold, brightness: brightness)
      .copyWith(
        primary: c.gold,
        onPrimary: c.onGold,
        primaryContainer: c.elevated,
        onPrimaryContainer: c.text,
        secondary: c.gold,
        onSecondary: c.onGold,
        secondaryContainer: goldTint,
        onSecondaryContainer: c.text,
        tertiary: c.gold,
        onTertiary: c.onGold,
        surface: c.surface,
        surfaceDim: c.background,
        surfaceBright: c.elevated,
        surfaceContainerLowest: c.background,
        surfaceContainerLow: c.surface,
        surfaceContainer: c.surface,
        surfaceContainerHigh: c.elevated,
        surfaceContainerHighest: c.elevated,
        onSurface: c.text,
        onSurfaceVariant: c.textSecondary,
        outline: c.textMuted,
        outlineVariant: c.border,
        inverseSurface: c.text,
        onInverseSurface: c.background,
        inversePrimary: c.goldBright,
        surfaceTint: const Color(0x00000000),
      );

  TextStyle style(
    double size,
    FontWeight weight, {
    double height = 1.4,
    Color? color,
    List<FontFeature>? features,
  }) => TextStyle(
    fontFamily: AppFonts.ui,
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: 0,
    color: color ?? c.text,
    fontFeatures: features,
  );
  TextStyle display(double size) => style(
    size,
    FontWeight.w600,
    height: 1.3,
    features: const [FontFeature.tabularFigures()],
  );
  final headline = style(24, FontWeight.w600);
  final title = style(18, FontWeight.w600);
  final body = style(16, FontWeight.w400, height: 1.6);
  final caption = style(13, FontWeight.w500, height: 1.5);
  final textTheme = TextTheme(
    displayLarge: display(40),
    displayMedium: display(40),
    displaySmall: display(32),
    headlineLarge: headline,
    headlineMedium: headline,
    headlineSmall: headline,
    titleLarge: title,
    titleMedium: style(16, FontWeight.w600),
    titleSmall: style(14, FontWeight.w600),
    bodyLarge: body,
    bodyMedium: body,
    bodySmall: caption.copyWith(color: c.textSecondary),
    labelLarge: style(14, FontWeight.w500),
    labelMedium: caption,
    labelSmall: caption,
  );

  RoundedRectangleBorder rounded(double radius, [Color? side]) =>
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: side == null ? BorderSide.none : BorderSide(color: side),
      );
  final buttonStyle = ButtonStyle(
    minimumSize: WidgetStatePropertyAll(
      Size(
        AppSpacing.minTouchTarget,
        largeControls ? 64 : AppSpacing.minTouchTarget,
      ),
    ),
    padding: const WidgetStatePropertyAll(
      EdgeInsetsDirectional.symmetric(horizontal: 20, vertical: 8),
    ),
    textStyle: WidgetStatePropertyAll(style(16, FontWeight.w600)),
    shape: WidgetStatePropertyAll(rounded(AppRadius.medium)),
    animationDuration: AppMotion.fast,
  );
  WidgetStateProperty<Color?> whenEnabled(Color color) =>
      WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled) ? c.textMuted : color,
      );

  OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.medium),
        borderSide: BorderSide(color: color, width: width),
      );

  return ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    extensions: [c],
    scaffoldBackgroundColor: c.background,
    canvasColor: c.surface,
    fontFamily: AppFonts.ui,
    textTheme: textTheme,
    dividerColor: c.border,
    splashColor: c.gold.withValues(alpha: 0.10),
    highlightColor: c.gold.withValues(alpha: 0.06),
    iconTheme: IconThemeData(color: c.text, size: AppIconSize.normal),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (context) => const Icon(AppIcons.back),
      closeButtonIconBuilder: (context) => const Icon(AppIcons.close),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      foregroundColor: c.text,
      surfaceTintColor: const Color(0x00000000),
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: AppSpacing.screenMargin,
      titleTextStyle: title.copyWith(fontSize: 20),
      systemOverlayStyle: systemOverlayStyle(brightness),
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: rounded(AppRadius.large, c.border),
    ),
    filledButtonTheme: FilledButtonThemeData(style: buttonStyle),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: buttonStyle.copyWith(
        foregroundColor: whenEnabled(c.text),
        side: WidgetStatePropertyAll(BorderSide(color: c.border)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(
          Size.square(AppSpacing.minTouchTarget),
        ),
        foregroundColor: whenEnabled(c.gold),
        textStyle: WidgetStatePropertyAll(style(14, FontWeight.w600)),
        shape: WidgetStatePropertyAll(rounded(AppRadius.medium)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        side: WidgetStatePropertyAll(BorderSide(color: c.border)),
        textStyle: WidgetStatePropertyAll(style(14, FontWeight.w500)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.surface,
      selectedColor: goldTint,
      disabledColor: c.surface,
      checkmarkColor: c.gold,
      labelStyle: style(14, FontWeight.w500),
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.selected) ? c.gold : c.border,
        ),
      ),
      shape: rounded(AppRadius.small),
      padding: const EdgeInsetsDirectional.all(8),
      elevation: 0,
      pressElevation: 0,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: c.surface,
      hintStyle: body.copyWith(color: c.textSecondary),
      labelStyle: body.copyWith(color: c.textSecondary),
      floatingLabelStyle: body.copyWith(color: c.gold),
      prefixIconColor: c.textSecondary,
      suffixIconColor: c.textSecondary,
      contentPadding: const EdgeInsetsDirectional.symmetric(
        horizontal: 16,
        vertical: 12,
      ),
      border: inputBorder(c.border),
      enabledBorder: inputBorder(c.border),
      focusedBorder: inputBorder(c.gold, 1.5),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.gold,
      selectionColor: c.gold.withValues(alpha: 0.3),
      selectionHandleColor: c.gold,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? c.onGold : c.textSecondary,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? c.gold : c.elevated,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? c.gold : c.textMuted,
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: c.gold,
      inactiveTrackColor: c.border,
      thumbColor: c.gold,
      overlayColor: c.gold.withValues(alpha: 0.12),
      valueIndicatorColor: c.gold,
      valueIndicatorTextStyle: style(14, FontWeight.w600, color: c.onGold),
      trackHeight: 3,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.elevated,
      surfaceTintColor: const Color(0x00000000),
      elevation: 0,
      shape: rounded(AppRadius.large, c.border),
      titleTextStyle: title,
      contentTextStyle: body,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.elevated,
      modalBackgroundColor: c.elevated,
      surfaceTintColor: const Color(0x00000000),
      elevation: 0,
      modalElevation: 0,
      dragHandleColor: c.textMuted,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.elevated,
      contentTextStyle: body,
      actionTextColor: c.gold,
      closeIconColor: c.textSecondary,
      elevation: 0,
      shape: rounded(AppRadius.medium, c.border),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.screenMargin,
      ),
      iconColor: c.textSecondary,
      titleTextStyle: body,
      subtitleTextStyle: caption.copyWith(color: c.textSecondary),
    ),
    expansionTileTheme: ExpansionTileThemeData(
      iconColor: c.gold,
      collapsedIconColor: c.textSecondary,
      textColor: c.text,
      collapsedTextColor: c.text,
      shape: const Border(),
      collapsedShape: const Border(),
    ),
    dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.gold,
      linearTrackColor: c.border,
      circularTrackColor: c.border,
    ),
    navigationBarTheme: NavigationBarThemeData(
      // The dock of app_shell.dart draws the surface and the indicator.
      surfaceTintColor: const Color(0x00000000),
      elevation: 0,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: AppIconSize.normal,
          color: states.contains(WidgetState.selected)
              ? c.gold
              : c.textSecondary,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return style(
          12.5,
          selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? c.gold : c.textSecondary,
        ).copyWith(overflow: TextOverflow.ellipsis);
      }),
    ),
  );
}
