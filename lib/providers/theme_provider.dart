import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/accent_colors.dart';
import '../config/constants.dart';

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(ThemeMode.system) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(AppKeys.themeMode);
    state = _parse(raw);
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppKeys.themeMode, mode.name);
  }

  ThemeMode _parse(String? raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }
}

final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier();
});

class AccentNotifier extends StateNotifier<AccentOption> {
  AccentNotifier() : super(AccentOptions.yellow) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(AppKeys.accentColor);
    if (raw != null) state = AccentOptions.byName(raw);
  }

  Future<void> set(AccentOption option) async {
    state = option;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppKeys.accentColor, option.name);
  }
}

final accentProvider =
    StateNotifierProvider<AccentNotifier, AccentOption>((ref) {
  return AccentNotifier();
});
