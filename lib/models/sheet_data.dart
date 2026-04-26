import 'package:flutter/material.dart';

class CellAddress {
  final int row;
  final int col;
  const CellAddress(this.row, this.col);

  String get key => '${columnLabel(col)}${row + 1}';

  static String columnLabel(int col) {
    var c = col;
    final buf = StringBuffer();
    do {
      buf.write(String.fromCharCode(65 + (c % 26)));
      c = (c ~/ 26) - 1;
    } while (c >= 0);
    return buf.toString().split('').reversed.join();
  }

  static CellAddress? parse(String key) {
    final match = RegExp(r'^([A-Z]+)(\d+)$').firstMatch(key.toUpperCase());
    if (match == null) return null;
    final letters = match.group(1)!;
    final number = int.tryParse(match.group(2)!) ?? 0;
    var col = 0;
    for (final ch in letters.codeUnits) {
      col = col * 26 + (ch - 64);
    }
    return CellAddress(number - 1, col - 1);
  }

  @override
  bool operator ==(Object other) =>
      other is CellAddress && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);
}

class CellFormat {
  final bool bold;
  final bool italic;
  final bool underline;
  final double fontSize;
  final String fontFamily;
  final Color? textColor;
  final Color? fillColor;
  final TextAlign alignment;
  final String numberFormat; // 'general', 'number', 'currency', 'percent', 'date', 'text'

  const CellFormat({
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.fontSize = 11,
    this.fontFamily = 'Space Mono',
    this.textColor,
    this.fillColor,
    this.alignment = TextAlign.left,
    this.numberFormat = 'general',
  });

  CellFormat copyWith({
    bool? bold,
    bool? italic,
    bool? underline,
    double? fontSize,
    String? fontFamily,
    Color? textColor,
    Color? fillColor,
    TextAlign? alignment,
    String? numberFormat,
    bool clearTextColor = false,
    bool clearFillColor = false,
  }) {
    return CellFormat(
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      underline: underline ?? this.underline,
      fontSize: fontSize ?? this.fontSize,
      fontFamily: fontFamily ?? this.fontFamily,
      textColor: clearTextColor ? null : (textColor ?? this.textColor),
      fillColor: clearFillColor ? null : (fillColor ?? this.fillColor),
      alignment: alignment ?? this.alignment,
      numberFormat: numberFormat ?? this.numberFormat,
    );
  }
}

class CellData {
  final String rawValue;
  final String displayValue;
  final CellFormat format;

  const CellData({
    this.rawValue = '',
    this.displayValue = '',
    this.format = const CellFormat(),
  });

  CellData copyWith({
    String? rawValue,
    String? displayValue,
    CellFormat? format,
  }) {
    return CellData(
      rawValue: rawValue ?? this.rawValue,
      displayValue: displayValue ?? this.displayValue,
      format: format ?? this.format,
    );
  }
}

class SheetTab {
  final String name;
  final Map<String, CellData> cells; // key: 'A1'
  final Map<int, double> rowHeights;
  final Map<int, double> colWidths;

  SheetTab({
    required this.name,
    Map<String, CellData>? cells,
    Map<int, double>? rowHeights,
    Map<int, double>? colWidths,
  })  : cells = cells ?? {},
        rowHeights = rowHeights ?? {},
        colWidths = colWidths ?? {};
}

class SheetData {
  final String id;
  String name;
  final List<SheetTab> tabs;
  int activeTabIndex;

  SheetData({
    required this.id,
    required this.name,
    required this.tabs,
    this.activeTabIndex = 0,
  });

  SheetTab get activeTab => tabs[activeTabIndex];
}
