import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// Assembles the Material theme from the SolarNexus tokens.
///
/// The app is dark-only by design: it is read at dawn and dusk on a phone held
/// outdoors, and the amber-on-indigo contrast is the identity. Committing to
/// one look means every colour can be chosen for that ground rather than
/// compromised across two.
class AppTheme {
  const AppTheme._();

  static ThemeData build() {
    const scheme = ColorScheme.dark(
      primary: AppColors.amber,
      onPrimary: AppColors.onAmber,
      secondary: AppColors.teal,
      onSecondary: AppColors.night,
      surface: AppColors.panel,
      onSurface: AppColors.textPrimary,
      error: AppColors.coral,
      onError: AppColors.night,
      outline: AppColors.grid,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.night,
      canvasColor: AppColors.night,

      textTheme: const TextTheme(
        displayLarge: AppText.hero,
        headlineMedium: AppText.titleLarge,
        titleMedium: AppText.title,
        bodyMedium: AppText.body,
        bodySmall: AppText.caption,
        labelSmall: AppText.label,
      ),

      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.night,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: AppText.title,
        iconTheme: IconThemeData(color: AppColors.textSecondary),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
      ),

      cardTheme: const CardThemeData(
        color: AppColors.panel,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.lg),
      ),

      dividerTheme: const DividerThemeData(
        color: AppColors.grid,
        thickness: 1,
        space: 1,
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.amber,
          foregroundColor: AppColors.onAmber,
          disabledBackgroundColor: AppColors.grid,
          disabledForegroundColor: AppColors.textMuted,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
          textStyle: AppText.button,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
          textStyle: AppText.button,
          side: const BorderSide(color: AppColors.grid),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.amber,
          textStyle: AppText.button,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.md,
            vertical: AppSpace.sm,
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.panelHigh,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg,
          vertical: AppSpace.lg,
        ),
        hintStyle: AppText.body.copyWith(color: AppColors.textMuted),
        labelStyle: AppText.body,
        floatingLabelStyle: AppText.body.copyWith(color: AppColors.amber),
        border: const OutlineInputBorder(
          borderRadius: AppRadius.md,
          borderSide: BorderSide(color: AppColors.grid),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: AppRadius.md,
          borderSide: BorderSide(color: AppColors.grid),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: AppRadius.md,
          borderSide: BorderSide(color: AppColors.amber, width: 1.6),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: AppRadius.md,
          borderSide: BorderSide(color: AppColors.coral),
        ),
        focusedErrorBorder: const OutlineInputBorder(
          borderRadius: AppRadius.md,
          borderSide: BorderSide(color: AppColors.coral, width: 1.6),
        ),
        errorStyle: AppText.caption.copyWith(color: AppColors.coral),
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.panel,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.amber.withValues(alpha: 0.16),
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected ? AppColors.amber : AppColors.textMuted,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return AppText.caption.copyWith(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? AppColors.amber : AppColors.textMuted,
          );
        }),
      ),

      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: AppColors.panel,
        indicatorColor: AppColors.amber.withValues(alpha: 0.16),
        selectedIconTheme:
            const IconThemeData(color: AppColors.amber, size: 24),
        unselectedIconTheme:
            const IconThemeData(color: AppColors.textMuted, size: 24),
        selectedLabelTextStyle: AppText.caption.copyWith(
          color: AppColors.amber,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelTextStyle: AppText.caption,
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.panelHigh,
        contentTextStyle: AppText.body.copyWith(color: AppColors.textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
      ),

      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.amber,
        linearTrackColor: AppColors.grid,
        circularTrackColor: AppColors.grid,
      ),

      splashFactory: InkSparkle.splashFactory,
    );
  }
}
