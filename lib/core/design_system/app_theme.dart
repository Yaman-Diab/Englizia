import 'package:englizia/core/design_system/app_palette.dart';
import 'package:englizia/core/design_system/app_semantic_colors.dart';
import 'package:englizia/core/design_system/app_spacing.dart';
import 'package:englizia/core/design_system/app_text_styles.dart';
import 'package:englizia/core/design_system/motion/app_page_transitions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Light and dark themes. Call inside `ScreenUtilInit` (text uses `.sp`).
abstract final class AppTheme {
  /// Reference screen for `flutter_screenutil`.
  static const designSize = Size(375, 812);

  /// The narrowest and widest phones the text follows. Past them it keeps
  /// their size: on a tablet it would double inside boxes that don't.
  static const _narrowestPhone = 320.0;
  static const _widestPhone = 430.0;

  /// `ScreenUtilInit.fontSizeResolver`: a design's text size on this screen.
  static double fontSize(num size, ScreenUtil screen) =>
      size *
      screen.screenWidth.clamp(_narrowestPhone, _widestPhone) /
      designSize.width;

  static ThemeData light({required bool isArabic}) =>
      _build(AppSemanticColors.light, _lightScheme, isArabic: isArabic);

  static ThemeData dark({required bool isArabic}) =>
      _build(AppSemanticColors.dark, _darkScheme, isArabic: isArabic);

  /// Android uses the app's fade + slide; iOS and macOS keep the native
  /// Cupertino transition with interactive edge-swipe back. macOS is listed
  /// because, left out of the map, Flutter 3.41 gives it a Zoom transition
  /// with the Cupertino duration.
  static const pageTransitionsTheme = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: AppPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
    },
  );

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppPalette.blue600,
    onPrimary: AppPalette.white,
    primaryContainer: AppPalette.blue100,
    onPrimaryContainer: AppPalette.blue700,
    secondary: AppPalette.cyan700,
    onSecondary: AppPalette.white,
    secondaryContainer: AppPalette.cyan100,
    onSecondaryContainer: AppPalette.cyan800,
    tertiary: AppPalette.amber700,
    onTertiary: AppPalette.white,
    tertiaryContainer: AppPalette.amber100,
    onTertiaryContainer: AppPalette.amber700,
    error: AppPalette.red700,
    onError: AppPalette.white,
    errorContainer: AppPalette.red100,
    onErrorContainer: AppPalette.red800,
    surface: AppPalette.white,
    onSurface: AppPalette.ink800,
    onSurfaceVariant: AppPalette.ink500,
    surfaceContainerLowest: AppPalette.white,
    surfaceContainerLow: AppPalette.white,
    surfaceContainer: AppPalette.ink50,
    surfaceContainerHigh: AppPalette.ink50,
    surfaceContainerHighest: AppPalette.ink100,
    outline: AppPalette.ink500,
    outlineVariant: AppPalette.ink100,
    inverseSurface: AppPalette.ink800,
    onInverseSurface: AppPalette.ink50,
    inversePrimary: AppPalette.blue300,
    shadow: AppPalette.black,
    scrim: AppPalette.black,
    surfaceTint: Colors.transparent,
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AppPalette.blue400,
    onPrimary: AppPalette.night950,
    primaryContainer: AppPalette.blue900,
    onPrimaryContainer: AppPalette.blue100,
    secondary: AppPalette.cyan300,
    onSecondary: AppPalette.night950,
    secondaryContainer: AppPalette.cyan900,
    onSecondaryContainer: AppPalette.cyan100,
    tertiary: AppPalette.amber300,
    onTertiary: AppPalette.night950,
    tertiaryContainer: AppPalette.amber900,
    onTertiaryContainer: AppPalette.amber100,
    error: AppPalette.red400,
    onError: AppPalette.night950,
    errorContainer: AppPalette.red900,
    onErrorContainer: AppPalette.red300,
    surface: AppPalette.night800,
    onSurface: AppPalette.night100,
    onSurfaceVariant: AppPalette.night300,
    surfaceContainerLowest: AppPalette.night950,
    surfaceContainerLow: AppPalette.night950,
    surfaceContainer: AppPalette.night900,
    surfaceContainerHigh: AppPalette.night700,
    surfaceContainerHighest: AppPalette.night600,
    outline: AppPalette.night400,
    outlineVariant: AppPalette.night600,
    inverseSurface: AppPalette.night100,
    onInverseSurface: AppPalette.night800,
    inversePrimary: AppPalette.blue600,
    shadow: AppPalette.black,
    scrim: AppPalette.black,
    surfaceTint: Colors.transparent,
  );

  static const _disabledInk = .75;

  static ThemeData _build(
    AppSemanticColors colors,
    ColorScheme scheme, {
    required bool isArabic,
  }) {
    final texts = AppTextStyles.build(
      color: colors.textPrimary,
      isArabic: isArabic,
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
    );
    const buttonMinSize = Size(AppSizes.minTapTarget, AppSizes.minTapTarget);
    const buttonPadding = EdgeInsetsDirectional.symmetric(
      horizontal: AppSpacing.xl,
      vertical: AppSpacing.md,
    );
    OutlineInputBorder inputBorder(
      Color color, [
      double width = AppSizes.outline,
    ]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      borderSide: BorderSide(color: color, width: width),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      fontFamily: texts.body.fontFamily,
      scaffoldBackgroundColor: colors.background,
      textTheme: texts.toTextTheme(),
      extensions: [colors, texts],
      pageTransitionsTheme: pageTransitionsTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.background,
        foregroundColor: colors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: texts.title,
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          side: BorderSide(color: colors.border, width: AppSizes.outline),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.primaryStrong,
          foregroundColor: colors.onPrimaryStrong,
          disabledBackgroundColor: colors.border,
          disabledForegroundColor: colors.textSecondary.withValues(
            alpha: _disabledInk,
          ),
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          textStyle: texts.button,
          shape: buttonShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.primary.text,
          backgroundColor: colors.surface,
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          textStyle: texts.button,
          shape: buttonShape,
          side: BorderSide(color: colors.border, width: AppSizes.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.primary.text,
          minimumSize: buttonMinSize,
          textStyle: texts.button,
          shape: buttonShape,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.soft,
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        hintStyle: texts.body.copyWith(color: colors.textSecondary),
        errorStyle: texts.caption.copyWith(color: colors.error.text),
        border: inputBorder(scheme.outline),
        enabledBorder: inputBorder(scheme.outline),
        focusedBorder: inputBorder(colors.primaryStrong),
        errorBorder: inputBorder(colors.error.fill),
        focusedErrorBorder: inputBorder(colors.error.fill),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colors.primary.surface,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? texts.captionStrong.copyWith(color: colors.primary.text)
              : texts.caption.copyWith(color: colors.textSecondary),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? colors.primary.text
                : colors.textSecondary,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: AppSizes.outline,
        space: AppSizes.outline,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: texts.body.copyWith(color: scheme.onInverseSurface),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colors.primary.fill,
        linearTrackColor: colors.primary.surface,
      ),
    );
  }
}
