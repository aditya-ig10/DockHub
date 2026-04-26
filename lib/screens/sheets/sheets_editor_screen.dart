import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../config/constants.dart';
import '../../models/app_type.dart';
import '../../models/editor_mode.dart';
import '../../models/sheet_data.dart';
import '../../providers/auth_provider.dart';
import '../../providers/drive_link_provider.dart';
import '../../providers/files_provider.dart';
import '../../providers/sheets_provider.dart';
import '../../services/drive_service.dart';
import '../../services/formula_engine.dart';
import '../../widgets/drive_loading_panel.dart';
import '../../widgets/neo_button.dart';

class SheetsEditorScreen extends ConsumerStatefulWidget {
  final String fileId;
  final String? fileName;
  final EditorMode mode;

  const SheetsEditorScreen({
    super.key,
    required this.fileId,
    this.fileName,
    this.mode = EditorMode.view,
  });

  @override
  ConsumerState<SheetsEditorScreen> createState() => _SheetsEditorScreenState();
}

class _SheetsEditorScreenState extends ConsumerState<SheetsEditorScreen> {
  static const _rows = 30;
  static const _cols = 16;
  static const double _defaultColWidth = 100;
  static const double _defaultRowHeight = 28;
  static const double _headerHeight = 26;
  static const double _rowHeaderWidth = 44;

  late EditorMode _mode;
  CellAddress _selected = const CellAddress(0, 0);
  late TextEditingController _formulaController;
  late TextEditingController _titleController;
  bool _saving = false;
  bool _titleEditing = false;
  bool _loadingFromDrive = false;
  bool _isFromDrive = false;

  @override
  void initState() {
    super.initState();
    _mode = widget.mode;
    _formulaController = TextEditingController();
    _titleController = TextEditingController();
    final looksLikeDriveId =
        RegExp(r'^[a-zA-Z0-9_\-]{20,}$').hasMatch(widget.fileId);
    _isFromDrive = looksLikeDriveId;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final hasLocal = ref.read(sheetsProvider).containsKey(widget.fileId);
      final data = ref
          .read(sheetsProvider.notifier)
          .getOrCreate(widget.fileId, name: widget.fileName);
      _titleController.text = data.name;
      _syncFormulaBar();
      if (mounted) setState(() {});

      if (looksLikeDriveId && !hasLocal) {
        await _loadFromDrive();
      }
    });
  }

  Future<void> _loadFromDrive() async {
    setState(() => _loadingFromDrive = true);
    try {
      final csv = await ref
          .read(driveServiceProvider)
          .importSheetCsv(widget.fileId);
      if (!mounted) return;
      _populateActiveTabFromCsv(csv);
      // Persist locally so subsequent opens are instant.
      ref.read(sheetsProvider.notifier).update(widget.fileId, _data);
      await ref
          .read(driveLinkProvider.notifier)
          .link(
            type: AppType.sheets,
            localId: widget.fileId,
            driveId: widget.fileId,
          );
      _syncFormulaBar();
    } on DriveException catch (e) {
      if (!mounted) return;
      _showSnack(e.toString());
    } catch (e) {
      if (!mounted) return;
      _showSnack('Could not load from Drive: $e');
    } finally {
      if (mounted) setState(() => _loadingFromDrive = false);
    }
  }

  void _populateActiveTabFromCsv(String csv) {
    final tab = _data.activeTab;
    tab.cells.clear();
    final rows = _parseCsv(csv);
    for (var r = 0; r < rows.length; r++) {
      final fields = rows[r];
      for (var c = 0; c < fields.length; c++) {
        final value = fields[c];
        if (value.isEmpty) continue;
        tab.cells[CellAddress(r, c).key] = CellData(
          rawValue: value,
          displayValue: value,
        );
      }
    }
    // Bold the first row as a header by default.
    if (rows.isNotEmpty) {
      for (var c = 0; c < rows.first.length; c++) {
        final key = CellAddress(0, c).key;
        final cell = tab.cells[key];
        if (cell != null) {
          tab.cells[key] = cell.copyWith(
            format: cell.format.copyWith(bold: true),
          );
        }
      }
    }
    setState(() {});
  }

  List<List<String>> _parseCsv(String csv) {
    final rows = <List<String>>[];
    final field = StringBuffer();
    final row = <String>[];
    var inQuotes = false;
    for (var i = 0; i < csv.length; i++) {
      final ch = csv[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < csv.length && csv[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          field.write(ch);
        }
      } else {
        if (ch == '"') {
          inQuotes = true;
        } else if (ch == ',') {
          row.add(field.toString());
          field.clear();
        } else if (ch == '\n' || ch == '\r') {
          if (ch == '\r' && i + 1 < csv.length && csv[i + 1] == '\n') i++;
          row.add(field.toString());
          field.clear();
          rows.add(List<String>.from(row));
          row.clear();
        } else {
          field.write(ch);
        }
      }
    }
    if (field.isNotEmpty || row.isNotEmpty) {
      row.add(field.toString());
      rows.add(row);
    }
    return rows;
  }

  @override
  void dispose() {
    _formulaController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  SheetData get _data =>
      ref.read(sheetsProvider)[widget.fileId] ??
      ref.read(sheetsProvider.notifier).getOrCreate(widget.fileId);

  SheetTab get _tab => _data.activeTab;

  void _syncFormulaBar() {
    final cell = _tab.cells[_selected.key];
    _formulaController.text = cell?.rawValue ?? '';
  }

  void _selectCell(CellAddress addr) {
    setState(() {
      _selected = addr;
      _syncFormulaBar();
    });
  }

  void _commitCellFromFormulaBar(String raw) {
    if (_mode.isView) return;
    final cells = _tab.cells;
    final existing = cells[_selected.key] ?? const CellData();
    cells[_selected.key] = existing.copyWith(
      rawValue: raw,
      displayValue: FormulaEngine.formatDisplay(
        raw,
        existing.format.numberFormat,
        cells,
      ),
    );
    _recomputeAll();
    _markSaving();
  }

  void _recomputeAll() {
    final cells = _tab.cells;
    final keys = cells.keys.toList();
    for (final key in keys) {
      final cell = cells[key]!;
      cells[key] = cell.copyWith(
        displayValue: FormulaEngine.formatDisplay(
          cell.rawValue,
          cell.format.numberFormat,
          cells,
        ),
      );
    }
    ref.read(sheetsProvider.notifier).update(widget.fileId, _data);
  }

  Future<void> _markSaving() async {
    setState(() => _saving = true);
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    setState(() => _saving = false);
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _updateSelectedFormat(CellFormat Function(CellFormat) fn) {
    if (_mode.isView) return;
    final cells = _tab.cells;
    final existing = cells[_selected.key] ?? const CellData();
    final newFormat = fn(existing.format);
    cells[_selected.key] = existing.copyWith(
      format: newFormat,
      displayValue: FormulaEngine.formatDisplay(
        existing.rawValue,
        newFormat.numberFormat,
        cells,
      ),
    );
    ref.read(sheetsProvider.notifier).update(widget.fileId, _data);
    _markSaving();
  }

  void _setActiveTab(int index) {
    setState(() {
      _data.activeTabIndex = index;
      _selected = const CellAddress(0, 0);
      _syncFormulaBar();
    });
  }

  void _addNewTab() {
    if (_mode.isView) return;
    _data.tabs.add(SheetTab(name: 'Sheet${_data.tabs.length + 1}'));
    setState(() {
      _data.activeTabIndex = _data.tabs.length - 1;
      _selected = const CellAddress(0, 0);
      _syncFormulaBar();
    });
    ref.read(sheetsProvider.notifier).update(widget.fileId, _data);
  }

  Future<void> _confirmTitle() async {
    final newName = _titleController.text.trim();
    if (newName.isNotEmpty) {
      ref.read(sheetsProvider.notifier).rename(widget.fileId, newName);
    }
    setState(() => _titleEditing = false);
    _markSaving();
  }

  void _toggleMode() {
    setState(() {
      _mode = _mode.isView ? EditorMode.edit : EditorMode.view;
    });
  }

  String _csvFromActiveTab() {
    final tab = _data.activeTab;
    int maxRow = 0;
    int maxCol = 0;
    for (final key in tab.cells.keys) {
      final addr = CellAddress.parse(key);
      if (addr == null) continue;
      if (addr.row > maxRow) maxRow = addr.row;
      if (addr.col > maxCol) maxCol = addr.col;
    }
    final buf = StringBuffer();
    for (var r = 0; r <= maxRow; r++) {
      final fields = <String>[];
      for (var c = 0; c <= maxCol; c++) {
        final cell = tab.cells[CellAddress(r, c).key];
        final value = cell?.displayValue.isNotEmpty == true
            ? cell!.displayValue
            : (cell?.rawValue ?? '');
        fields.add(_csvEscape(value));
      }
      buf.writeln(fields.join(','));
    }
    return buf.toString();
  }

  String _csvEscape(String value) {
    final needsQuote =
        value.contains(',') || value.contains('"') || value.contains('\n');
    final escaped = value.replaceAll('"', '""');
    return needsQuote ? '"$escaped"' : escaped;
  }

  Future<void> _backupToDrive() async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      _showSnack('Sign in with Google to enable Drive backup.');
      return;
    }
    final firebaseUser = ref.read(authStateProvider).value;
    final isGoogleUser =
        firebaseUser?.providerData.any((p) => p.providerId == 'google.com') ??
        false;
    if (!isGoogleUser) {
      _showSnack('Connect Google to back up to Drive…');
      final token = await ref
          .read(googleAuthServiceProvider)
          .signInInteractive();
      if (token == null) {
        _showSnack('Google sign-in cancelled.');
        return;
      }
    }

    _showSnack('Backing up to Drive…');
    try {
      final csv = _csvFromActiveTab();
      final existingDriveId = ref
          .read(driveLinkProvider.notifier)
          .driveIdFor(AppType.sheets, widget.fileId);
      final driveFile = await ref
          .read(driveServiceProvider)
          .backupSheet(
            name: _data.name,
            csv: csv.isEmpty ? '\n' : csv,
            driveFileId: existingDriveId,
          );
      await ref
          .read(driveLinkProvider.notifier)
          .link(
            type: AppType.sheets,
            localId: widget.fileId,
            driveId: driveFile.id,
          );
      ref.invalidate(filesProvider(AppType.sheets));
      if (mounted) _showSnack('Backed up "${driveFile.name}" to Drive ✓');
    } on DriveException catch (e) {
      if (mounted && e.needsReconnect) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Drive sign-in expired.'),
            action: SnackBarAction(
              label: 'RECONNECT',
              onPressed: () async {
                final token = await ref
                    .read(googleAuthServiceProvider)
                    .signInInteractive();
                if (token != null) unawaited(_backupToDrive());
              },
            ),
          ),
        );
      } else if (mounted) {
        _showSnack('Drive backup failed: $e');
      }
    } catch (e) {
      if (mounted) _showSnack('Drive backup failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch provider to refresh on changes.
    ref.watch(sheetsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _buildAppBar(border),
                if (_isFromDrive) _buildDriveStrip(),
                _buildFormulaBar(border),
                if (_mode.isEdit) _buildToolbar(border),
                Expanded(child: _buildSheetGrid()),
                _buildTabBar(border),
              ],
            ),
            if (_loadingFromDrive)
              Positioned.fill(
                child: ColoredBox(
                  color: Theme.of(context).colorScheme.surface.withValues(
                    alpha: 0.85,
                  ),
                  child: const Center(
                    child: DriveLoadingPanel(
                      label: 'LOADING SHEET FROM DRIVE…',
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDriveStrip() {
    return DriveSourceStrip(loading: _loadingFromDrive);
  }

  Widget _buildAppBar(Color border) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final accent = Theme.of(context).colorScheme.secondary;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(bottom: BorderSide(color: border, width: 2)),
      ),
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, size: 22),
            onPressed: () => context.pop(),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _titleEditing && _mode.isEdit
                    ? TextField(
                        controller: _titleController,
                        autofocus: true,
                        style: GoogleFonts.spaceMono(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: fg,
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                        onSubmitted: (_) => _confirmTitle(),
                        onTapOutside: (_) => _confirmTitle(),
                      )
                    : InkWell(
                        onTap: _mode.isEdit
                            ? () => setState(() => _titleEditing = true)
                            : null,
                        child: Text(
                          _titleController.text.isEmpty
                              ? 'Untitled Sheet'
                              : _titleController.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.spaceMono(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: fg,
                          ),
                        ),
                      ),
                Text(
                  _saving ? 'Saving…' : 'Saved ✓',
                  style: GoogleFonts.spaceMono(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: fg.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          if (_mode.isView)
            NeoButton(
              label: 'EDIT',
              variant: NeoButtonVariant.accent,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              onPressed: _toggleMode,
            ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: Icon(Icons.more_vert, color: fg),
            color: Theme.of(context).colorScheme.surface,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.zero,
            ),
            onSelected: (v) {
              switch (v) {
                case 'backup':
                  unawaited(_backupToDrive());
                  break;
                case 'export':
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Export (mock)')),
                  );
                  break;
                case 'share':
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('Share (mock)')));
                  break;
                case 'print':
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('Print (mock)')));
                  break;
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'backup',
                child: Row(
                  children: [
                    const Icon(Icons.cloud_upload_outlined, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      'Backup to Drive',
                      style: GoogleFonts.spaceMono(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              _menuItem('export', 'Export CSV', accent),
              _menuItem('share', 'Share', accent),
              _menuItem('print', 'Print', accent),
            ],
          ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _menuItem(String value, String label, Color accent) {
    return PopupMenuItem(
      value: value,
      child: Text(
        label,
        style: GoogleFonts.spaceMono(fontSize: 12, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildFormulaBar(Color border) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(bottom: BorderSide(color: border, width: 2)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(color: border, width: 1),
            ),
            child: Text(
              'fx',
              style: GoogleFonts.spaceMono(
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.bold,
                color: fg,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Container(
            width: 60,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(color: border, width: 1),
            ),
            child: Text(
              _selected.key,
              style: GoogleFonts.spaceMono(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: fg,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Container(
              height: 32,
              decoration: BoxDecoration(
                border: Border.all(color: border, width: 1),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: TextField(
                controller: _formulaController,
                readOnly: _mode.isView,
                onSubmitted: _commitCellFromFormulaBar,
                style: GoogleFonts.spaceMono(fontSize: 12, color: fg),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar(Color border) {
    final cells = _tab.cells;
    final fmt = cells[_selected.key]?.format ?? const CellFormat();
    return Container(
      height: 50,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(bottom: BorderSide(color: border, width: 2)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(
          children: [
            _toolBtn(
              icon: Icons.format_bold,
              active: fmt.bold,
              onTap: () =>
                  _updateSelectedFormat((f) => f.copyWith(bold: !f.bold)),
            ),
            _toolBtn(
              icon: Icons.format_italic,
              active: fmt.italic,
              onTap: () =>
                  _updateSelectedFormat((f) => f.copyWith(italic: !f.italic)),
            ),
            _toolBtn(
              icon: Icons.format_underline,
              active: fmt.underline,
              onTap: () => _updateSelectedFormat(
                (f) => f.copyWith(underline: !f.underline),
              ),
            ),
            _divider(),
            _toolBtn(
              icon: Icons.format_align_left,
              active: fmt.alignment == TextAlign.left,
              onTap: () => _updateSelectedFormat(
                (f) => f.copyWith(alignment: TextAlign.left),
              ),
            ),
            _toolBtn(
              icon: Icons.format_align_center,
              active: fmt.alignment == TextAlign.center,
              onTap: () => _updateSelectedFormat(
                (f) => f.copyWith(alignment: TextAlign.center),
              ),
            ),
            _toolBtn(
              icon: Icons.format_align_right,
              active: fmt.alignment == TextAlign.right,
              onTap: () => _updateSelectedFormat(
                (f) => f.copyWith(alignment: TextAlign.right),
              ),
            ),
            _divider(),
            _colorBtn(
              tooltip: 'Text color',
              icon: Icons.format_color_text,
              activeColor: fmt.textColor,
              palette: const [
                Colors.black,
                Colors.red,
                Colors.blue,
                Colors.green,
                Colors.orange,
                Colors.purple,
              ],
              onPick: (c) => _updateSelectedFormat(
                (f) => c == null
                    ? f.copyWith(clearTextColor: true)
                    : f.copyWith(textColor: c),
              ),
            ),
            _colorBtn(
              tooltip: 'Fill color',
              icon: Icons.format_color_fill,
              activeColor: fmt.fillColor,
              palette: const [
                Color(0xFFFFE500),
                Color(0xFFFFA500),
                Color(0xFFB7E778),
                Color(0xFFADD8E6),
                Color(0xFFFFC0CB),
                Color(0xFFE0E0E0),
              ],
              onPick: (c) => _updateSelectedFormat(
                (f) => c == null
                    ? f.copyWith(clearFillColor: true)
                    : f.copyWith(fillColor: c),
              ),
            ),
            _divider(),
            _numberFormatBtn(fmt.numberFormat),
            _divider(),
            _toolBtn(
              icon: Icons.add_box_outlined,
              tooltip: 'Insert row above',
              onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Insert row (mock)')),
              ),
            ),
            _toolBtn(
              icon: Icons.delete_outline,
              tooltip: 'Clear cell',
              onTap: () {
                if (_mode.isView) return;
                _tab.cells.remove(_selected.key);
                ref.read(sheetsProvider.notifier).update(widget.fileId, _data);
                _formulaController.text = '';
                setState(() {});
                _markSaving();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _divider() {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: fg.withValues(alpha: 0.3),
    );
  }

  Widget _toolBtn({
    required IconData icon,
    bool active = false,
    String? tooltip,
    required VoidCallback onTap,
  }) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final accent = Theme.of(context).colorScheme.secondary;
    return Tooltip(
      message: tooltip ?? '',
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: 32,
          height: 32,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: active ? accent : Colors.transparent,
            border: Border.all(color: fg, width: 1),
          ),
          child: Icon(icon, size: 16, color: active ? Colors.black : fg),
        ),
      ),
    );
  }

  Widget _colorBtn({
    required IconData icon,
    required Color? activeColor,
    required List<Color> palette,
    required void Function(Color?) onPick,
    String? tooltip,
  }) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Tooltip(
      message: tooltip ?? '',
      child: PopupMenuButton<Color?>(
        tooltip: '',
        position: PopupMenuPosition.under,
        color: Theme.of(context).colorScheme.surface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        onSelected: onPick,
        itemBuilder: (_) => [
          PopupMenuItem<Color?>(
            value: null,
            child: Text(
              'None',
              style: GoogleFonts.spaceMono(
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          for (final c in palette)
            PopupMenuItem<Color?>(
              value: c,
              child: Row(
                children: [
                  Container(width: 18, height: 18, color: c),
                  const SizedBox(width: 8),
                  Text(
                    _colorName(c),
                    style: GoogleFonts.spaceMono(fontSize: 11),
                  ),
                ],
              ),
            ),
        ],
        child: Container(
          width: 38,
          height: 32,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(border: Border.all(color: fg, width: 1)),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, size: 14, color: fg),
              Positioned(
                bottom: 2,
                left: 4,
                right: 4,
                child: Container(
                  height: 4,
                  color: activeColor ?? Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _colorName(Color c) {
    final v = c.toARGB32();
    if (v == Colors.black.toARGB32()) return 'Black';
    if (v == const Color(0xFFFFE500).toARGB32()) return 'Yellow';
    if (v == 0xFFFFA500) return 'Orange';
    if (v == 0xFFB7E778) return 'Green';
    if (v == 0xFFADD8E6) return 'Blue';
    if (v == 0xFFFFC0CB) return 'Pink';
    if (v == 0xFFE0E0E0) return 'Gray';
    return '';
  }

  Widget _numberFormatBtn(String current) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return PopupMenuButton<String>(
      tooltip: 'Number format',
      position: PopupMenuPosition.under,
      color: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      onSelected: (v) =>
          _updateSelectedFormat((f) => f.copyWith(numberFormat: v)),
      itemBuilder: (_) => [
        for (final entry in {
          'general': 'General',
          'number': 'Number',
          'currency': 'Currency (₹)',
          'percent': 'Percent',
          'date': 'Date',
          'text': 'Text',
        }.entries)
          PopupMenuItem(
            value: entry.key,
            child: Text(
              entry.value,
              style: GoogleFonts.spaceMono(fontSize: 11),
            ),
          ),
      ],
      child: Container(
        height: 32,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(border: Border.all(color: fg, width: 1)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '123',
              style: GoogleFonts.spaceMono(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: fg,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.arrow_drop_down, size: 16, color: fg),
          ],
        ),
      ),
    );
  }

  Widget _buildSheetGrid() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final cellBorder = isDark
        ? const Color(0xFF333333)
        : const Color(0xFFE0E0E0);

    return InteractiveViewer(
      minScale: 0.5,
      maxScale: 3.0,
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(
            children: [
              // Column headers
              Row(
                children: [
                  Container(
                    width: _rowHeaderWidth,
                    height: _headerHeight,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      border: Border.all(color: border, width: 0.5),
                    ),
                  ),
                  for (var c = 0; c < _cols; c++)
                    _buildColHeader(c, cellBorder),
                ],
              ),
              // Rows
              for (var r = 0; r < _rows; r++)
                Row(
                  children: [
                    _buildRowHeader(r, cellBorder),
                    for (var c = 0; c < _cols; c++)
                      _buildCell(r, c, cellBorder),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildColHeader(int col, Color border) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final accent = Theme.of(context).colorScheme.secondary;
    final isActive = _selected.col == col;
    return Container(
      width: _defaultColWidth,
      height: _headerHeight,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isActive
            ? accent.withValues(alpha: 0.4)
            : Theme.of(context).colorScheme.surface,
        border: Border.all(color: border, width: 0.5),
      ),
      child: Text(
        CellAddress.columnLabel(col),
        style: GoogleFonts.spaceMono(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: fg,
        ),
      ),
    );
  }

  Widget _buildRowHeader(int row, Color border) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final accent = Theme.of(context).colorScheme.secondary;
    final isActive = _selected.row == row;
    return Container(
      width: _rowHeaderWidth,
      height: _defaultRowHeight,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isActive
            ? accent.withValues(alpha: 0.4)
            : Theme.of(context).colorScheme.surface,
        border: Border.all(color: border, width: 0.5),
      ),
      child: Text(
        '${row + 1}',
        style: GoogleFonts.spaceMono(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: fg,
        ),
      ),
    );
  }

  Widget _buildCell(int row, int col, Color border) {
    final addr = CellAddress(row, col);
    final cell = _tab.cells[addr.key];
    final fg = Theme.of(context).colorScheme.onSurface;
    final accent = Theme.of(context).colorScheme.secondary;
    final isSelected = _selected == addr;

    final fmt = cell?.format ?? const CellFormat();
    final display = cell?.displayValue ?? '';

    return GestureDetector(
      onTap: () => _selectCell(addr),
      onDoubleTap: _mode.isEdit ? () => _showCellEditor(addr) : null,
      child: Container(
        width: _defaultColWidth,
        height: _defaultRowHeight,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color:
              fmt.fillColor ??
              (isSelected ? accent.withValues(alpha: 0.1) : null),
          border: Border.all(
            color: isSelected ? accent : border,
            width: isSelected ? 2 : 0.5,
          ),
        ),
        alignment: _alignmentToWidget(fmt.alignment),
        child: Text(
          display,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: fmt.alignment,
          style: GoogleFonts.spaceMono(
            fontSize: fmt.fontSize,
            fontWeight: fmt.bold ? FontWeight.bold : FontWeight.normal,
            fontStyle: fmt.italic ? FontStyle.italic : FontStyle.normal,
            decoration: fmt.underline
                ? TextDecoration.underline
                : TextDecoration.none,
            color: fmt.textColor ?? fg,
          ),
        ),
      ),
    );
  }

  Alignment _alignmentToWidget(TextAlign align) {
    switch (align) {
      case TextAlign.center:
        return Alignment.center;
      case TextAlign.right:
        return Alignment.centerRight;
      default:
        return Alignment.centerLeft;
    }
  }

  Future<void> _showCellEditor(CellAddress addr) async {
    final cell = _tab.cells[addr.key];
    final controller = TextEditingController(text: cell?.rawValue ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(
          'Cell ${addr.key}',
          style: GoogleFonts.spaceMono(fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Value or =formula',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (result != null) {
      _commitCellFromFormulaBar(result);
      _formulaController.text = result;
    }
  }

  Widget _buildTabBar(Color border) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final accent = Theme.of(context).colorScheme.secondary;
    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(top: BorderSide(color: border, width: 2)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          children: [
            for (var i = 0; i < _data.tabs.length; i++)
              GestureDetector(
                onTap: () => _setActiveTab(i),
                child: Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: i == _data.activeTabIndex
                        ? accent
                        : Colors.transparent,
                    border: Border.all(color: border, width: 1),
                  ),
                  child: Text(
                    _data.tabs[i].name,
                    style: GoogleFonts.spaceMono(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: i == _data.activeTabIndex ? Colors.black : fg,
                    ),
                  ),
                ),
              ),
            if (_mode.isEdit)
              GestureDetector(
                onTap: _addNewTab,
                child: Container(
                  width: 32,
                  height: 30,
                  decoration: BoxDecoration(
                    border: Border.all(color: border, width: 1),
                  ),
                  child: Icon(Icons.add, size: 16, color: fg),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
