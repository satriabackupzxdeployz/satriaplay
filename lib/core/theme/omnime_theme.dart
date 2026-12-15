import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'omnime_colors.dart';

/// Builds Omnime's dark theme using bundled-safe typography and system chrome tokens.
abstract final class OmnimeTheme {
  static ThemeData dark() {
    const baseTextTheme = TextTheme(
      displayLarge: TextStyle(
        color: OmnimeColors.textBright,
        fontSize: 32,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
        height: 1.15,
      ),
      headlineLarge: TextStyle(
        color: OmnimeColors.textBright,
        fontSize: 28,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        height: 1.18,
      ),
      headlineMedium: TextStyle(
        color: OmnimeColors.textBright,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        height: 1.24,
      ),
      titleLarge: TextStyle(
        color: OmnimeColors.textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      titleMedium: TextStyle(
        color: OmnimeColors.textPrimary,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(
        color: OmnimeColors.textPrimary,
        fontSize: 15,
        fontWeight: FontWeight.w400,
      ),
      bodyMedium: TextStyle(
        color: OmnimeColors.textSecondary,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
      ),
      bodySmall: TextStyle(
        color: OmnimeColors.textMuted,
        fontSize: 12,
        fontWeight: FontWeight.w400,
      ),
      labelLarge: TextStyle(
        color: OmnimeColors.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      labelMedium: TextStyle(
        color: OmnimeColors.textSubtle,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: OmnimeColors.obsidian,
      canvasColor: OmnimeColors.obsidian,
      colorScheme: const ColorScheme.dark(
        primary: OmnimeColors.primaryBlue,
        secondary: OmnimeColors.accentBlue,
        surface: OmnimeColors.surfaceCard,
        error: OmnimeColors.errorCrimson,
        onPrimary: OmnimeColors.textPrimary,
        onSecondary: OmnimeColors.textPrimary,
        onSurface: OmnimeColors.textPrimary,
        onError: Colors.white,
      ),
      textTheme: baseTextTheme,
      dividerColor: OmnimeColors.divider,
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: OmnimeColors.primaryBlue,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          elevation: 0,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: OmnimeColors.surfaceCard,
        contentTextStyle: const TextStyle(
          color: OmnimeColors.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        ),
      ),
    );
  }

  static const SystemUiOverlayStyle systemOverlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: OmnimeColors.obsidian,
    systemNavigationBarIconBrightness: Brightness.light,
  );
}
