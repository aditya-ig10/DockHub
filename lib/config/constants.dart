import 'package:flutter/material.dart';

class AppColors {
  // Light
  static const lightBg = Color(0xFFFFFBF0);
  static const lightPrimary = Color(0xFF000000);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightBorder = Color(0xFF000000);
  static const lightShadow = Color(0xFF000000);
  static const lightError = Color(0xFFFF3333);

  // Dark
  static const darkBg = Color(0xFF0A0A0A);
  static const darkPrimary = Color(0xFFFFFFFF);
  static const darkSurface = Color(0xFF1A1A1A);
  static const darkBorder = Color(0xFFFFFFFF);
  static const darkShadow = Color(0xFFFFE500);
  static const darkError = Color(0xFFFF5555);

  // Shared
  static const accent = Color(0xFFFFE500);

  // Category accents
  static const docsBlue = Color(0xFF2A6DF4);
  static const sheetsGreen = Color(0xFF0F9D58);
  static const slidesOrange = Color(0xFFF4B400);
}

class AppStrings {
  static const appName = 'DOCKHUB';
  static const tagline = 'DOCS · SHEETS · SLIDES';
  static const version = '1.0.0';
  static const build = '1';
}

class AppKeys {
  static const onboardingDone = 'onboarding_done';
  static const themeMode = 'theme_mode';
  static const accentColor = 'accent_color';
  static const sessionActive = 'session_active';
}
