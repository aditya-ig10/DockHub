import 'package:flutter/material.dart';

class AccentOption {
  final String name;
  final Color lightColor;
  final Color darkColor;

  const AccentOption({
    required this.name,
    required this.lightColor,
    required this.darkColor,
  });

  Color colorFor(Brightness b) =>
      b == Brightness.dark ? darkColor : lightColor;
}

class AccentOptions {
  static const yellow = AccentOption(
    name: 'YELLOW',
    lightColor: Color(0xFFFFE500),
    darkColor: Color(0xFFFFE500),
  );
  static const red = AccentOption(
    name: 'RED',
    lightColor: Color(0xFFFF3B3B),
    darkColor: Color(0xFFFF6B6B),
  );
  static const cyan = AccentOption(
    name: 'CYAN',
    lightColor: Color(0xFF00E5FF),
    darkColor: Color(0xFF00B8D9),
  );
  static const green = AccentOption(
    name: 'GREEN',
    lightColor: Color(0xFF00FF87),
    darkColor: Color(0xFF00C96E),
  );
  static const purple = AccentOption(
    name: 'PURPLE',
    lightColor: Color(0xFFB388FF),
    darkColor: Color(0xFF9C5FFF),
  );
  static const orange = AccentOption(
    name: 'ORANGE',
    lightColor: Color(0xFFFF6D00),
    darkColor: Color(0xFFFF8C00),
  );

  static const List<AccentOption> all = [
    yellow,
    red,
    cyan,
    green,
    purple,
    orange,
  ];

  static AccentOption byName(String? name) {
    return all.firstWhere(
      (o) => o.name == name,
      orElse: () => yellow,
    );
  }
}
