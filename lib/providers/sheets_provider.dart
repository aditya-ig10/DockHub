import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../models/sheet_data.dart';

// ---------------------------------------------------------------------------
// Serialisation helpers
// ---------------------------------------------------------------------------

Color? _colorFromInt(dynamic v) =>
    v == null ? null : Color(v as int);

int? _colorToInt(Color? c) => c?.toARGB32();

CellFormat _fmtFromMap(Map<String, dynamic> m) => CellFormat(
      bold: m['bold'] as bool? ?? false,
      italic: m['italic'] as bool? ?? false,
      underline: m['underline'] as bool? ?? false,
      fontSize: (m['fontSize'] as num?)?.toDouble() ?? 11,
      fontFamily: m['fontFamily'] as String? ?? 'Space Mono',
      textColor: _colorFromInt(m['textColor']),
      fillColor: _colorFromInt(m['fillColor']),
      alignment: TextAlign.values.firstWhere(
          (e) => e.name == (m['alignment'] as String?),
          orElse: () => TextAlign.left),
      numberFormat: m['numberFormat'] as String? ?? 'general',
    );

Map<String, dynamic> _fmtToMap(CellFormat f) => {
      'bold': f.bold,
      'italic': f.italic,
      'underline': f.underline,
      'fontSize': f.fontSize,
      'fontFamily': f.fontFamily,
      'textColor': _colorToInt(f.textColor),
      'fillColor': _colorToInt(f.fillColor),
      'alignment': f.alignment.name,
      'numberFormat': f.numberFormat,
    };

CellData _cellFromMap(Map<String, dynamic> m) => CellData(
      rawValue: m['rawValue'] as String? ?? '',
      displayValue: m['displayValue'] as String? ?? '',
      format: _fmtFromMap((m['format'] as Map<String, dynamic>?) ?? {}),
    );

Map<String, dynamic> _cellToMap(CellData c) => {
      'rawValue': c.rawValue,
      'displayValue': c.displayValue,
      'format': _fmtToMap(c.format),
    };

SheetTab _tabFromMap(Map<String, dynamic> m) {
  final tab = SheetTab(
    name: m['name'] as String? ?? 'Sheet1',
    rowHeights: {
      for (final e in ((m['rowHeights'] as Map?) ?? {}).entries)
        int.parse(e.key as String): (e.value as num).toDouble()
    },
    colWidths: {
      for (final e in ((m['colWidths'] as Map?) ?? {}).entries)
        int.parse(e.key as String): (e.value as num).toDouble()
    },
  );
  final cells = m['cells'] as Map<String, dynamic>? ?? {};
  for (final entry in cells.entries) {
    tab.cells[entry.key] =
        _cellFromMap(entry.value as Map<String, dynamic>);
  }
  return tab;
}

Map<String, dynamic> _tabToMap(SheetTab t) => {
      'name': t.name,
      'cells': {for (final e in t.cells.entries) e.key: _cellToMap(e.value)},
      'rowHeights': {for (final e in t.rowHeights.entries) '${e.key}': e.value},
      'colWidths': {for (final e in t.colWidths.entries) '${e.key}': e.value},
    };

SheetData _sheetFromMap(Map<String, dynamic> m) => SheetData(
      id: m['id'] as String,
      name: m['name'] as String? ?? 'Untitled Sheet',
      tabs: (m['tabs'] as List<dynamic>)
          .map((t) => _tabFromMap(t as Map<String, dynamic>))
          .toList(),
      activeTabIndex: m['activeTabIndex'] as int? ?? 0,
    );

Map<String, dynamic> _sheetToMap(SheetData s) => {
      'id': s.id,
      'name': s.name,
      'tabs': s.tabs.map(_tabToMap).toList(),
      'activeTabIndex': s.activeTabIndex,
    };


SheetData _buildBlankSheet(String id, String name) =>
    SheetData(id: id, name: name, tabs: [SheetTab(name: 'Sheet1')]);


class SheetsNotifier extends StateNotifier<Map<String, SheetData>> {
  SheetsNotifier() : super(const {}) {
    _bootstrap();
  }

  // ── Disk helpers ──────────────────────────────────────────────────────────

  Future<Directory> _sheetsDir() async {
    final base = Platform.isAndroid
        ? (await getExternalStorageDirectory() ??
            await getApplicationDocumentsDirectory())
        : await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/DockHub/Sheets');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  String _safeId(String id) => id.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');

  Future<File> _fileFor(String id) async {
    final dir = await _sheetsDir();
    return File('${dir.path}/${_safeId(id)}.json');
  }

  /// Load all persisted sheets from disk (merges with in-memory defaults).
  Future<void> _bootstrap() async {
    try {
      final dir = await _sheetsDir();
      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList();

      final loaded = <String, SheetData>{};
      for (final file in files) {
        try {
          final raw = await file.readAsString();
          final map = jsonDecode(raw) as Map<String, dynamic>;
          final sheet = _sheetFromMap(map);
          loaded[sheet.id] = sheet;
        } catch (e) {
          debugPrint('Skip invalid sheet file ${file.path}: $e');
        }
      }

      if (loaded.isNotEmpty) {
        // Persisted data overrides in-memory defaults for same IDs.
        state = {...state, ...loaded};
      }
    } catch (e) {
      debugPrint('SheetsNotifier._bootstrap error: $e');
    }
  }

  Future<void> _saveToDisk(String id, SheetData data) async {
    try {
      final file = await _fileFor(id);
      await file.writeAsString(jsonEncode(_sheetToMap(data)));
    } catch (e) {
      debugPrint('SheetsNotifier._saveToDisk error: $e');
    }
  }

  // ── Public API ────────────────────────────────────────────────────────────

  /// Returns the unique name "base", "base (2)", "base (3)" … based on existing names.
  String uniqueName(String base) {
    final existingNames = state.values.map((s) => s.name).toSet();
    if (!existingNames.contains(base)) return base;
    var i = 2;
    while (existingNames.contains('$base ($i)')) {
      i++;
    }
    return '$base ($i)';
  }

  SheetData getOrCreate(String id, {String? name}) {
    final existing = state[id];
    if (existing != null) return existing;
    final finalName = uniqueName(name ?? 'Untitled Sheet');
    final created = _buildBlankSheet(id, finalName);
    state = {...state, id: created};
    _saveToDisk(id, created);
    return created;
  }

  void update(String id, SheetData data) {
    state = {...state, id: data};
    _saveToDisk(id, data);
  }

  void rename(String id, String name) {
    final existing = state[id];
    if (existing == null) return;
    existing.name = name;
    state = {...state};
    _saveToDisk(id, existing);
  }

  Future<void> delete(String id) async {
    final next = {...state}..remove(id);
    state = next;
    try {
      final file = await _fileFor(id);
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugPrint('SheetsNotifier.delete error: $e');
    }
  }
}

final sheetsProvider =
    StateNotifierProvider<SheetsNotifier, Map<String, SheetData>>(
  (ref) => SheetsNotifier(),
);
