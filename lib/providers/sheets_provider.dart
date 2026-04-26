import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/sheet_data.dart';

SheetData _buildBudgetSheet() {
  final sheet1 = SheetTab(name: 'Sheet1');
  void put(String key, String raw, {CellFormat? format}) {
    sheet1.cells[key] = CellData(
      rawValue: raw,
      displayValue: raw,
      format: format ?? const CellFormat(),
    );
  }

  const headerFmt = CellFormat(
    bold: true,
    fillColor: Color(0xFFE0E0E0),
    alignment: TextAlign.center,
  );
  const totalFmt = CellFormat(
    bold: true,
    fillColor: Color(0xFFFFE500),
  );

  // Headers
  put('A1', 'Category', format: headerFmt);
  put('B1', 'Jan', format: headerFmt);
  put('C1', 'Feb', format: headerFmt);
  put('D1', 'Mar', format: headerFmt);
  put('E1', 'Total', format: headerFmt);

  // Rows
  final categories = [
    ['Rent', '15000', '15000', '15000'],
    ['Food', '6500', '7200', '6800'],
    ['Transport', '2400', '2200', '2600'],
    ['Utilities', '1800', '1900', '1850'],
    ['Entertainment', '1200', '950', '1500'],
  ];
  for (var i = 0; i < categories.length; i++) {
    final row = i + 2;
    put('A$row', categories[i][0]);
    put('B$row', categories[i][1]);
    put('C$row', categories[i][2]);
    put('D$row', categories[i][3]);
    put('E$row', '=B$row+C$row+D$row');
  }

  // Totals row
  put('A7', 'Total', format: totalFmt);
  put('B7', '=SUM(B2:B6)', format: totalFmt);
  put('C7', '=SUM(C2:C6)', format: totalFmt);
  put('D7', '=SUM(D2:D6)', format: totalFmt);
  put('E7', '=SUM(E2:E6)', format: totalFmt);

  final sheet2 = SheetTab(name: 'Notes');
  sheet2.cells['A1'] = const CellData(
    rawValue: 'Notes',
    displayValue: 'Notes',
    format: CellFormat(bold: true),
  );
  sheet2.cells['A2'] = const CellData(
    rawValue: 'Add observations here',
    displayValue: 'Add observations here',
  );

  return SheetData(
    id: 's_min_1',
    name: 'Budget 2024',
    tabs: [sheet1, sheet2],
  );
}

SheetData _buildInventorySheet() {
  final sheet1 = SheetTab(name: 'Inventory');
  void put(String key, String raw, {CellFormat? format}) {
    sheet1.cells[key] = CellData(
      rawValue: raw,
      displayValue: raw,
      format: format ?? const CellFormat(),
    );
  }

  const headerFmt = CellFormat(bold: true, fillColor: Color(0xFFB7E778));

  put('A1', 'SKU', format: headerFmt);
  put('B1', 'Product', format: headerFmt);
  put('C1', 'Qty', format: headerFmt);
  put('D1', 'Price', format: headerFmt);
  put('E1', 'Value', format: headerFmt);

  final products = [
    ['SKU-001', 'Notebook', '120', '49'],
    ['SKU-002', 'Pen Pack', '300', '99'],
    ['SKU-003', 'Marker Set', '85', '249'],
    ['SKU-004', 'Sticky Notes', '210', '89'],
    ['SKU-005', 'Tape Roll', '60', '149'],
  ];
  for (var i = 0; i < products.length; i++) {
    final row = i + 2;
    put('A$row', products[i][0]);
    put('B$row', products[i][1]);
    put('C$row', products[i][2]);
    put('D$row', products[i][3]);
    put('E$row', '=C$row*D$row');
  }
  put('A7', 'Total Value', format: const CellFormat(bold: true));
  put('E7', '=SUM(E2:E6)',
      format: const CellFormat(bold: true, fillColor: Color(0xFFFFE500)));

  return SheetData(
    id: 's_min_2',
    name: 'Inventory',
    tabs: [sheet1],
  );
}

SheetData _buildBlankSheet(String id, String name) {
  return SheetData(
    id: id,
    name: name,
    tabs: [SheetTab(name: 'Sheet1')],
  );
}

class SheetsNotifier extends StateNotifier<Map<String, SheetData>> {
  SheetsNotifier()
      : super({
          's_min_1': _buildBudgetSheet(),
          's_min_2': _buildInventorySheet(),
        });

  SheetData getOrCreate(String id, {String? name}) {
    final existing = state[id];
    if (existing != null) return existing;
    final created = _buildBlankSheet(id, name ?? 'Untitled Sheet');
    state = {...state, id: created};
    return created;
  }

  void update(String id, SheetData data) {
    state = {...state, id: data};
  }

  void rename(String id, String name) {
    final existing = state[id];
    if (existing == null) return;
    existing.name = name;
    state = {...state};
  }
}

final sheetsProvider =
    StateNotifierProvider<SheetsNotifier, Map<String, SheetData>>(
  (ref) => SheetsNotifier(),
);
