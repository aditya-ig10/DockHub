import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'constants.dart';

class AppTheme {
  static TextTheme _textTheme(Color fg) {
    final bebas = GoogleFonts.bebasNeueTextTheme();
    final mono = GoogleFonts.spaceMonoTextTheme();
    return TextTheme(
      displayLarge: bebas.displayLarge?.copyWith(
        color: fg,
        fontSize: 72,
        letterSpacing: 6,
        height: 1,
      ),
      displayMedium: bebas.displayMedium?.copyWith(
        color: fg,
        fontSize: 56,
        letterSpacing: 4,
        height: 1,
      ),
      displaySmall: bebas.displaySmall?.copyWith(
        color: fg,
        fontSize: 40,
        letterSpacing: 3,
        height: 1,
      ),
      headlineLarge: bebas.headlineLarge?.copyWith(
        color: fg,
        fontSize: 34,
        letterSpacing: 2,
      ),
      headlineMedium: bebas.headlineMedium?.copyWith(
        color: fg,
        fontSize: 28,
        letterSpacing: 2,
      ),
      headlineSmall: bebas.headlineSmall?.copyWith(
        color: fg,
        fontSize: 22,
        letterSpacing: 1.5,
      ),
      titleLarge: bebas.titleLarge?.copyWith(
        color: fg,
        fontSize: 20,
        letterSpacing: 1.5,
      ),
      titleMedium: mono.titleMedium?.copyWith(
        color: fg,
        fontWeight: FontWeight.bold,
        fontSize: 16,
      ),
      titleSmall: mono.titleSmall?.copyWith(
        color: fg,
        fontWeight: FontWeight.bold,
        fontSize: 14,
      ),
      bodyLarge: mono.bodyLarge?.copyWith(color: fg, fontSize: 15),
      bodyMedium: mono.bodyMedium?.copyWith(color: fg, fontSize: 14),
      bodySmall: mono.bodySmall?.copyWith(color: fg, fontSize: 12),
      labelLarge: mono.labelLarge?.copyWith(
        color: fg,
        fontWeight: FontWeight.bold,
        fontSize: 14,
        letterSpacing: 1,
      ),
      labelMedium: mono.labelMedium?.copyWith(
        color: fg,
        fontWeight: FontWeight.bold,
        fontSize: 12,
        letterSpacing: 1,
      ),
      labelSmall: mono.labelSmall?.copyWith(
        color: fg,
        fontWeight: FontWeight.bold,
        fontSize: 10,
        letterSpacing: 1,
      ),
    );
  }

  static ThemeData light() {
    const fg = AppColors.lightPrimary;
    const bg = AppColors.lightBg;
    const surface = AppColors.lightSurface;
    const border = AppColors.lightBorder;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.light(
        primary: fg,
        onPrimary: AppColors.accent,
        secondary: AppColors.accent,
        onSecondary: fg,
        surface: surface,
        onSurface: fg,
        error: AppColors.lightError,
        onError: Colors.white,
      ),
      textTheme: _textTheme(fg),
      appBarTheme: const AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: bg,
        foregroundColor: fg,
        centerTitle: false,
        shape: Border(bottom: BorderSide(color: border, width: 2)),
      ),
      cardTheme: const CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: border, width: 2),
          borderRadius: BorderRadius.zero,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: fg,
          foregroundColor: AppColors.accent,
          elevation: 0,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
            side: BorderSide(color: border, width: 2),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: GoogleFonts.spaceMono(
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
            fontSize: 14,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: border, width: 2),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: border, width: 2),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: AppColors.accent, width: 3),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: AppColors.lightError, width: 2),
        ),
        focusedErrorBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: AppColors.lightError, width: 3),
        ),
        labelStyle: GoogleFonts.spaceMono(color: fg, fontSize: 13),
        hintStyle:
            GoogleFonts.spaceMono(color: fg.withValues(alpha: 0.5), fontSize: 14),
        errorStyle:
            GoogleFonts.spaceMono(color: AppColors.lightError, fontSize: 12),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surface,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedItemColor: fg,
        unselectedItemColor: fg,
      ),
      dividerTheme: const DividerThemeData(
        color: border,
        thickness: 2,
        space: 0,
      ),
      iconTheme: const IconThemeData(color: fg, size: 22),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(fg),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? AppColors.accent
                : surface),
      ),
    );
  }

  static ThemeData dark() {
    const fg = AppColors.darkPrimary;
    const bg = AppColors.darkBg;
    const surface = AppColors.darkSurface;
    const border = AppColors.darkBorder;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
        primary: fg,
        onPrimary: AppColors.accent,
        secondary: AppColors.accent,
        onSecondary: Colors.black,
        surface: surface,
        onSurface: fg,
        error: AppColors.darkError,
        onError: Colors.black,
      ),
      textTheme: _textTheme(fg),
      appBarTheme: const AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: bg,
        foregroundColor: fg,
        centerTitle: false,
        shape: Border(bottom: BorderSide(color: border, width: 2)),
      ),
      cardTheme: const CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: border, width: 2),
          borderRadius: BorderRadius.zero,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.black,
          elevation: 0,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
            side: BorderSide(color: border, width: 2),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: GoogleFonts.spaceMono(
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
            fontSize: 14,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: border, width: 2),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: border, width: 2),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: fg, width: 3),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: AppColors.darkError, width: 2),
        ),
        focusedErrorBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: AppColors.darkError, width: 3),
        ),
        labelStyle: GoogleFonts.spaceMono(color: fg, fontSize: 13),
        hintStyle:
            GoogleFonts.spaceMono(color: fg.withValues(alpha: 0.5), fontSize: 14),
        errorStyle:
            GoogleFonts.spaceMono(color: AppColors.darkError, fontSize: 12),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surface,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedItemColor: fg,
        unselectedItemColor: fg,
      ),
      dividerTheme: const DividerThemeData(
        color: border,
        thickness: 2,
        space: 0,
      ),
      iconTheme: const IconThemeData(color: fg, size: 22),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(fg),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? AppColors.accent
                : surface),
      ),
    );
  }
}
