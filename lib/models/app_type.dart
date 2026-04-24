import 'package:flutter/material.dart';

import '../config/constants.dart';

enum AppType {
  docs,
  sheets,
  slides;

  String get label {
    switch (this) {
      case AppType.docs:
        return 'DOCS';
      case AppType.sheets:
        return 'SHEETS';
      case AppType.slides:
        return 'SLIDES';
    }
  }

  String get singular {
    switch (this) {
      case AppType.docs:
        return 'DOC';
      case AppType.sheets:
        return 'SHEET';
      case AppType.slides:
        return 'SLIDE';
    }
  }

  IconData get icon {
    switch (this) {
      case AppType.docs:
        return Icons.description_outlined;
      case AppType.sheets:
        return Icons.grid_on_outlined;
      case AppType.slides:
        return Icons.slideshow_outlined;
    }
  }

  Color get accent {
    switch (this) {
      case AppType.docs:
        return AppColors.docsBlue;
      case AppType.sheets:
        return AppColors.sheetsGreen;
      case AppType.slides:
        return AppColors.slidesOrange;
    }
  }

  String get editorUrl {
    switch (this) {
      case AppType.docs:
        return 'https://docs.google.com/document/d/MOCK_ID/edit';
      case AppType.sheets:
        return 'https://docs.google.com/spreadsheets/d/MOCK_ID/edit';
      case AppType.slides:
        return 'https://docs.google.com/presentation/d/MOCK_ID/edit';
    }
  }

  static AppType fromString(String? raw) {
    switch (raw) {
      case 'sheets':
        return AppType.sheets;
      case 'slides':
        return AppType.slides;
      default:
        return AppType.docs;
    }
  }

  String get routeName => name;
}
