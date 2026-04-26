import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/templates/docs_templates.dart';
import '../../models/app_type.dart';
import '../../models/editor_mode.dart';
import '../../providers/auth_provider.dart';
import '../../providers/docs_draft_provider.dart';
import '../../providers/drive_link_provider.dart';
import '../../providers/files_provider.dart';
import '../../services/drive_service.dart';
import '../../widgets/drive_loading_panel.dart';
import '../../widgets/neo_button.dart';
import 'package:share_plus/share_plus.dart' show Share, XFile;

enum _RibbonTab { text, styles, paragraph, insert }

enum _PagePreset { a4, letter, legal }

enum _PageOrientation { portrait, landscape }

enum _PageMarginPreset { narrow, normal, wide }

extension _RibbonTabLabel on _RibbonTab {
  String get label {
    switch (this) {
      case _RibbonTab.text:
        return 'TEXT';
      case _RibbonTab.styles:
        return 'STYLES';
      case _RibbonTab.paragraph:
        return 'PARAGRAPH';
      case _RibbonTab.insert:
        return 'INSERT';
    }
  }
}

extension _PagePresetMeta on _PagePreset {
  String get label {
    switch (this) {
      case _PagePreset.a4:
        return 'A4';
      case _PagePreset.letter:
        return 'Letter';
      case _PagePreset.legal:
        return 'Legal';
    }
  }

  Size get size {
    switch (this) {
      case _PagePreset.a4:
        return const Size(595.44, 841.68);
      case _PagePreset.letter:
        return const Size(612, 792);
      case _PagePreset.legal:
        return const Size(612, 1008);
    }
  }
}

extension _PageOrientationMeta on _PageOrientation {
  String get label {
    switch (this) {
      case _PageOrientation.portrait:
        return 'Portrait';
      case _PageOrientation.landscape:
        return 'Landscape';
    }
  }
}

extension _PageMarginPresetMeta on _PageMarginPreset {
  String get label {
    switch (this) {
      case _PageMarginPreset.narrow:
        return 'Narrow';
      case _PageMarginPreset.normal:
        return 'Normal';
      case _PageMarginPreset.wide:
        return 'Wide';
    }
  }

  double get horizontal {
    switch (this) {
      case _PageMarginPreset.narrow:
        return 36;
      case _PageMarginPreset.normal:
        return 72;
      case _PageMarginPreset.wide:
        return 108;
    }
  }
}

class DocsEditorScreen extends ConsumerStatefulWidget {
  final String fileId;
  final String? templateKey;
  final String? initialName;
  final EditorMode mode;

  const DocsEditorScreen({
    super.key,
    required this.fileId,
    this.templateKey,
    this.initialName,
    this.mode = EditorMode.view,
  });

  @override
  ConsumerState<DocsEditorScreen> createState() => _DocsEditorScreenState();
}

class _DocsEditorScreenState extends ConsumerState<DocsEditorScreen> {
  static const _fontFamilies = [
    'Default',
    'Arial',
    'Courier New',
    'Georgia',
    'Times New Roman',
    'Trebuchet MS',
    'Verdana',
    'Bebas Neue',
  ];

  static const _fontSizes = [
    '8',
    '9',
    '10',
    '11',
    '12',
    '14',
    '16',
    '18',
    '20',
    '24',
    '28',
    '32',
    '36',
    '48',
    '72',
  ];

  static const _lineSpacings = [1.0, 1.15, 1.5, 2.0];

  late final QuillController _controller;
  late final FocusNode _focusNode;
  late final ScrollController _scrollController;
  late final TextEditingController _titleController;
  late EditorMode _mode;

  Timer? _saveDebounce;
  bool _titleEditing = false;
  bool _isSaving = false;
  bool _isDirty = false;
  bool _focusMode = false;
  bool _isPageSettingsSheetOpen = false;
  bool _showRuler = true;
  bool _showPageShadow = true;
  int _wordCount = 0;
  int _characterCount = 0;
  _RibbonTab _activeRibbon = _RibbonTab.text;
  _PagePreset _pagePreset = _PagePreset.a4;
  _PageOrientation _pageOrientation = _PageOrientation.portrait;
  _PageMarginPreset _marginPreset = _PageMarginPreset.normal;
  double _zoom = 1.0;
  late String _lastPlainText;
  bool _loadingFromDrive = false;
  bool _isFromDrive = false;
  String? _driveFileId;

  @override
  void initState() {
    super.initState();
    _mode = widget.mode;
    _focusNode = FocusNode();
    _scrollController = ScrollController();

    final drafts = ref.read(docsDraftProvider);
    final draft = drafts[widget.fileId];
    final template = DocsTemplates.byKey(widget.templateKey);
    final fallbackTitle = _fallbackTitle(template);
    final deltaJson = draft?.deltaJson ?? template.deltaJson;

    _titleController =
        TextEditingController(text: draft?.title ?? fallbackTitle)
          ..addListener(() {
            setState(() {
              _isDirty = true;
              _isSaving = true;
            });
            _queueSave();
          });

    _controller = QuillController(
      document: Document.fromJson(deltaJson),
      selection: const TextSelection.collapsed(offset: 0),
    )..addListener(_onDocChanged);

    _lastPlainText = _controller.document.toPlainText();
    _syncCounters(_lastPlainText);

    // If the file came from Drive (id matches Drive's pattern) and we don't
    // already have a local cached copy, kick off an import on the next frame.
    final hasLocal = drafts.containsKey(widget.fileId);
    final looksLikeDriveId =
        RegExp(r'^[a-zA-Z0-9_\-]{20,}$').hasMatch(widget.fileId);
    if (looksLikeDriveId) {
      _isFromDrive = true;
      _driveFileId = widget.fileId;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (looksLikeDriveId && !hasLocal) {
        await _loadFromDrive();
      } else {
        await _persistNewDocumentIfNeeded();
      }
    });
  }

  Future<void> _loadFromDrive() async {
    if (_driveFileId == null) return;
    setState(() => _loadingFromDrive = true);
    try {
      final driveService = ref.read(driveServiceProvider);
      final text = await driveService.importDocText(_driveFileId!);
      if (!mounted) return;
      // Replace the document with the imported plain text. Quill stores a
      // trailing newline as a Delta op so we always end with one.
      final normalized = text.endsWith('\n') ? text : '$text\n';
      _controller.document = Document.fromJson([
        {'insert': normalized},
      ]);
      _controller.updateSelection(
        const TextSelection.collapsed(offset: 0),
        ChangeSource.local,
      );
      _lastPlainText = _controller.document.toPlainText();
      _syncCounters(_lastPlainText);
      // Cache locally so subsequent opens are instant.
      await ref
          .read(docsDraftProvider.notifier)
          .save(
            fileId: widget.fileId,
            title: _titleController.text.trim().isEmpty
                ? 'Untitled Document'
                : _titleController.text.trim(),
            deltaJson: _controller.document.toDelta().toJson(),
          );
      // Remember the Drive id so subsequent backups overwrite the same file.
      await ref
          .read(driveLinkProvider.notifier)
          .link(
            type: AppType.docs,
            localId: widget.fileId,
            driveId: _driveFileId!,
          );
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

  String _fallbackTitle(DocsTemplate template) {
    final passed = widget.initialName?.trim();
    if (passed != null && passed.isNotEmpty) return passed;
    return template.title;
  }

  void _syncCounters(String plainText) {
    _wordCount = _calculateWordCount(plainText);
    _characterCount = plainText.replaceAll('\n', '').length;
  }

  void _onDocChanged() {
    final plainText = _controller.document.toPlainText();
    final changed = plainText != _lastPlainText;

    setState(() {
      _syncCounters(plainText);
      if (changed) {
        _lastPlainText = plainText;
        _isDirty = true;
        _isSaving = true;
      }
    });

    if (changed) _queueSave();
  }

  int _calculateWordCount(String plainText) {
    final tokens = plainText.trim().split(RegExp(r'\s+'));
    if (tokens.isEmpty || (tokens.length == 1 && tokens.first.isEmpty)) {
      return 0;
    }
    return tokens.length;
  }

  int get _estimatedPageCount => math.max(1, (_characterCount / 1700).ceil());

  void _queueSave() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(seconds: 1), _saveNow);
  }

  Future<void> _persistNewDocumentIfNeeded() async {
    final notifier = ref.read(docsDraftProvider.notifier);
    final exists = await notifier.hasDocument(widget.fileId);
    if (exists) return;
    // Deduplicate the title against already-saved docs.
    final rawTitle = _titleController.text.trim();
    final uniqueName = notifier.uniqueTitle(
      rawTitle.isEmpty ? 'Untitled Document' : rawTitle,
    );
    // Update the title field if the name was changed.
    if (uniqueName != rawTitle) {
      _titleController.text = uniqueName;
    }
    await notifier.save(
      fileId: widget.fileId,
      title: uniqueName,
      deltaJson: _controller.document.toDelta().toJson(),
    );
  }

  Future<void> _persistDraft() async {
    await ref
        .read(docsDraftProvider.notifier)
        .save(
          fileId: widget.fileId,
          title: _titleController.text.trim().isEmpty
              ? 'Untitled Document'
              : _titleController.text.trim(),
          deltaJson: _controller.document.toDelta().toJson(),
        );
  }

  void _saveNow() {
    unawaited(_persistDraft());
    if (!mounted) return;
    setState(() {
      _isSaving = false;
      _isDirty = false;
    });
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    if (_isDirty) unawaited(_persistDraft());
    _controller.removeListener(_onDocChanged);
    _controller.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  bool _isAttrActive(Attribute<dynamic> attr) {
    final attrs = _controller.getSelectionStyle().attributes;
    return attrs[attr.key]?.value == attr.value;
  }

  void _toggleInline(Attribute<dynamic> attr) {
    final attrs = _controller.getSelectionStyle().attributes;
    if (attrs.containsKey(attr.key)) {
      _controller.formatSelection(Attribute.clone(attr, null));
    } else {
      _controller.formatSelection(attr);
    }
  }

  void _clearFormatting() {
    for (final Attribute<dynamic> attr in [
      Attribute.bold,
      Attribute.italic,
      Attribute.underline,
      Attribute.strikeThrough,
      Attribute.color,
      Attribute.background,
      Attribute.size,
      Attribute.font,
      Attribute.link,
      Attribute.blockQuote,
      Attribute.header,
      Attribute.list,
      Attribute.align,
      Attribute.indent,
      Attribute.lineHeight,
    ]) {
      _controller.formatSelection(Attribute.clone(attr, null));
    }
  }

  Future<void> _pickFontSize() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final current =
            _controller
                .getSelectionStyle()
                .attributes[Attribute.size.key]
                ?.value
                ?.toString() ??
            '14';
        return SafeArea(
          child: ListView(
            children: _fontSizes
                .map(
                  (size) => ListTile(
                    title: Text(
                      size,
                      style: GoogleFonts.spaceMono(
                        fontWeight: FontWeight.bold,
                        color: current == size
                            ? Theme.of(context).colorScheme.secondary
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    onTap: () => Navigator.of(context).pop(size),
                  ),
                )
                .toList(),
          ),
        );
      },
    );
    if (selected != null) {
      _controller.formatSelection(SizeAttribute(selected));
    }
  }

  Future<void> _insertLink() async {
    final linkController = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Insert Link',
          style: GoogleFonts.spaceMono(fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: linkController,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'https://example.com'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(linkController.text),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (value == null || value.trim().isEmpty) return;
    final link = value.trim();
    if (_controller.selection.isCollapsed) {
      final offset = _controller.selection.baseOffset;
      _controller.replaceText(
        offset,
        0,
        link,
        TextSelection.collapsed(offset: offset + link.length),
      );
      _controller.updateSelection(
        TextSelection(baseOffset: offset, extentOffset: offset + link.length),
        ChangeSource.local,
      );
    }
    _controller.formatSelection(LinkAttribute(link));
  }

  void _insertDivider() {
    final offset = _controller.selection.baseOffset;
    _controller.replaceText(
      offset,
      0,
      '\n--------------------\n',
      TextSelection.collapsed(offset: offset + 22),
    );
  }

  void _applyHeader(Attribute<int?>? header) {
    _controller.formatSelection(
      header ?? Attribute.clone(Attribute.header, null),
    );
  }

  void _showActionSnack(String action) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$action (mock action in Phase 2)')));
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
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
      // Trigger interactive sign-in to attach a Google identity to this account.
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
      final draft = ref.read(docsDraftProvider)[widget.fileId];
      final title = (draft?.title ?? _titleController.text).trim().isEmpty
          ? 'Untitled Document'
          : (draft?.title ?? _titleController.text).trim();
      final plainText = _controller.document.toPlainText();
      final existingDriveId = ref
          .read(driveLinkProvider.notifier)
          .driveIdFor(AppType.docs, widget.fileId);

      final driveFile = await ref
          .read(driveServiceProvider)
          .backupDoc(
            name: title,
            plainText: plainText.isEmpty ? ' ' : plainText,
            driveFileId: existingDriveId,
          );

      await ref
          .read(driveLinkProvider.notifier)
          .link(
            type: AppType.docs,
            localId: widget.fileId,
            driveId: driveFile.id,
          );

      // Refresh Drive listings so MY DRIVE section shows the new file.
      ref.invalidate(filesProvider(AppType.docs));

      if (mounted) {
        _showSnack('Backed up "${driveFile.name}" to Drive ✓');
      }
    } on DriveException catch (e) {
      // Offer one-tap re-sign-in if Drive auth needs refreshing.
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

  Future<void> _exportAsPdf() async {
    final path = await ref
        .read(docsDraftProvider.notifier)
        .exportPdf(widget.fileId);
    if (!mounted) return;
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to export this document.')),
      );
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('PDF exported to: $path')));
  }

  /// Exports the doc as PDF then launches the system Open-In / Share sheet
  /// so the user can open it in any external app (PDF viewer, email, etc.).
  Future<void> _openInExternalApp() async {
    _showActionSnack('Preparing document…');
    final path = await ref
        .read(docsDraftProvider.notifier)
        .exportPdf(widget.fileId);
    if (!mounted) return;
    if (path == null) {
      _showActionSnack('Could not prepare document for sharing.');
      return;
    }
    await Share.shareXFiles([
      XFile(path),
    ], subject: _titleController.text.trim());
  }

  Future<void> _openPageSettingsSheet() async {
    if (_isPageSettingsSheetOpen) return;
    setState(() => _isPageSettingsSheetOpen = true);
    final fg = Theme.of(context).colorScheme.onSurface;
    final sheetHeight = (MediaQuery.sizeOf(context).height * 0.72).clamp(
      260.0,
      560.0,
    );
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: Border(top: BorderSide(color: fg, width: 2)),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: SizedBox(
            height: sheetHeight,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
              child: _PageSettingsControls(
                compact: false,
                pagePreset: _pagePreset,
                pageOrientation: _pageOrientation,
                marginPreset: _marginPreset,
                zoom: _zoom,
                showRuler: _showRuler,
                showPageShadow: _showPageShadow,
                focusMode: _focusMode,
                wordCount: _wordCount,
                pageCount: _estimatedPageCount,
                onPagePresetChanged: (value) =>
                    setState(() => _pagePreset = value),
                onPageOrientationChanged: (value) =>
                    setState(() => _pageOrientation = value),
                onMarginPresetChanged: (value) =>
                    setState(() => _marginPreset = value),
                onZoomChanged: (value) =>
                    setState(() => _zoom = value.clamp(0.75, 1.5)),
                onShowRulerChanged: (value) =>
                    setState(() => _showRuler = value),
                onShowPageShadowChanged: (value) =>
                    setState(() => _showPageShadow = value),
                onFocusModeChanged: (value) =>
                    setState(() => _focusMode = value),
              ),
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    setState(() => _isPageSettingsSheetOpen = false);
  }

  String _hex(Color color) {
    final r = color.r.toInt().toRadixString(16).padLeft(2, '0');
    final g = color.g.toInt().toRadixString(16).padLeft(2, '0');
    final b = color.b.toInt().toRadixString(16).padLeft(2, '0');
    return '#${r.toUpperCase()}${g.toUpperCase()}${b.toUpperCase()}';
  }

  Color _parseHexColor(String? value, Color fallback) {
    if (value == null) return fallback;
    final normalized = value.trim().replaceAll('#', '');
    if (normalized.length != 6) return fallback;
    final parsed = int.tryParse(normalized, radix: 16);
    if (parsed == null) return fallback;
    return Color(0xFF000000 | parsed);
  }

  Size _scaledPageSize() {
    final base = _pagePreset.size;
    final oriented = _pageOrientation == _PageOrientation.portrait
        ? base
        : Size(base.height, base.width);
    return Size(oriented.width * _zoom, oriented.height * _zoom);
  }

  double _horizontalPagePadding(double pageWidth) {
    final scaled = _marginPreset.horizontal * _zoom;
    final maxAllowed = math.max(24.0, (pageWidth / 2) - 36);
    return math.max(24.0, math.min(maxAllowed, scaled));
  }

  double _verticalPagePadding(double horizontalPadding) =>
      math.max(34, horizontalPadding * 0.9);

  Widget _buildTitleWidget(Color fg) {
    if (_titleEditing) {
      return TextField(
        controller: _titleController,
        autofocus: true,
        style: GoogleFonts.spaceMono(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: fg,
        ),
        decoration: const InputDecoration(
          border: InputBorder.none,
          isDense: true,
          contentPadding: EdgeInsets.zero,
        ),
        onTapOutside: (_) {
          FocusScope.of(context).unfocus();
          setState(() => _titleEditing = false);
          _saveNow();
        },
        onSubmitted: (_) {
          setState(() => _titleEditing = false);
          _saveNow();
        },
      );
    }

    return InkWell(
      onTap: () => setState(() => _titleEditing = true),
      child: Row(
        children: [
          Flexible(
            child: Text(
              _titleController.text.trim().isEmpty
                  ? 'Untitled Document'
                  : _titleController.text.trim(),
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.spaceMono(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: fg,
              ),
            ),
          ),
          if (_isDirty)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(left: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.secondary,
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, bool wideLayout) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(bottom: BorderSide(color: fg, width: 2)),
      ),
      child: Row(
        children: [
          _HeaderIconButton(
            icon: Icons.arrow_back,
            tooltip: 'Back',
            onTap: () {
              _saveNow();
              context.pop();
            },
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildTitleWidget(fg),
                const SizedBox(height: 2),
                Text(
                  _mode.isView
                      ? 'Read-only · $_wordCount words · ~${(_wordCount / 200).ceil()} min read'
                      : (_isSaving ? 'Saving...' : 'Saved ✓'),
                  style: GoogleFonts.spaceMono(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: fg.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
          if (!_focusMode && !wideLayout && _mode.isEdit)
            _HeaderIconButton(
              icon: _isPageSettingsSheetOpen ? Icons.tune : Icons.tune_outlined,
              tooltip: 'Page settings',
              active: _isPageSettingsSheetOpen,
              onTap: _openPageSettingsSheet,
            ),
          if (_mode.isView)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: NeoButton(
                label: 'EDIT',
                variant: NeoButtonVariant.accent,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                onPressed: () => setState(() => _mode = EditorMode.edit),
              ),
            ),
          _HeaderIconButton(
            icon: _focusMode
                ? Icons.center_focus_strong
                : Icons.center_focus_weak,
            tooltip: _focusMode ? 'Exit focus mode' : 'Focus mode',
            active: _focusMode,
            onTap: () {
              setState(() {
                _focusMode = !_focusMode;
              });
            },
          ),
          _HeaderIconButton(
            icon: Icons.share,
            tooltip: 'Share',
            onTap: () => _showActionSnack('Share tapped'),
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            onSelected: (value) {
              switch (value) {
                case 'backup':
                  unawaited(_backupToDrive());
                  break;
                case 'openin':
                  unawaited(_openInExternalApp());
                  break;
                case 'pdf':
                  unawaited(_exportAsPdf());
                  break;
                case 'docx':
                  _showActionSnack('Export as DOCX');
                  break;
                case 'rename':
                  setState(() => _titleEditing = true);
                  break;
                case 'delete':
                  _showActionSnack('Delete');
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'backup',
                child: Row(
                  children: const [
                    Icon(Icons.cloud_upload_outlined, size: 16),
                    SizedBox(width: 8),
                    Text('Backup to Drive'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'openin',
                child: Row(
                  children: const [
                    Icon(Icons.open_in_new, size: 16),
                    SizedBox(width: 8),
                    Text('Open in…'),
                  ],
                ),
              ),
              const PopupMenuItem(value: 'pdf', child: Text('Export as PDF')),
              const PopupMenuItem(value: 'docx', child: Text('Export as DOCX')),
              const PopupMenuItem(value: 'rename', child: Text('Rename')),
              const PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
            child: const _HeaderIconButton(
              icon: Icons.more_vert,
              tooltip: 'More',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRibbonTabs(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(bottom: BorderSide(color: fg, width: 1)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: _RibbonTab.values
              .map(
                (tab) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _RibbonTabButton(
                    label: tab.label,
                    active: _activeRibbon == tab,
                    onTap: () => setState(() => _activeRibbon = tab),
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  Widget _buildRibbonPanel(BuildContext context) {
    final attrs = _controller.getSelectionStyle().attributes;
    final activeFont =
        attrs[Attribute.font.key]?.value?.toString() ?? _fontFamilies.first;
    final activeSize = attrs[Attribute.size.key]?.value?.toString() ?? '14';
    final activeLineHeight =
        attrs[Attribute.lineHeight.key]?.value?.toString() ?? '1.0';
    final textColor = _parseHexColor(
      attrs[Attribute.color.key]?.value?.toString(),
      Colors.black,
    );
    final highlightColor = _parseHexColor(
      attrs[Attribute.background.key]?.value?.toString(),
      const Color(0xFFFFFF00),
    );

    List<Widget> groups;
    switch (_activeRibbon) {
      case _RibbonTab.text:
        groups = [
          _ToolbarGroup(
            title: 'Style',
            children: [
              _ToolIconButton(
                icon: Icons.format_bold,
                active: _isAttrActive(Attribute.bold),
                tooltip: 'Bold',
                onTap: () => _toggleInline(Attribute.bold),
              ),
              _ToolIconButton(
                icon: Icons.format_italic,
                active: _isAttrActive(Attribute.italic),
                tooltip: 'Italic',
                onTap: () => _toggleInline(Attribute.italic),
              ),
              _ToolIconButton(
                icon: Icons.format_underline,
                active: _isAttrActive(Attribute.underline),
                tooltip: 'Underline',
                onTap: () => _toggleInline(Attribute.underline),
              ),
              _ToolIconButton(
                icon: Icons.strikethrough_s,
                active: _isAttrActive(Attribute.strikeThrough),
                tooltip: 'Strikethrough',
                onTap: () => _toggleInline(Attribute.strikeThrough),
              ),
              _ToolIconButton(
                icon: Icons.format_clear,
                active: false,
                tooltip: 'Clear format',
                onTap: _clearFormatting,
              ),
            ],
          ),
          _ToolbarGroup(
            title: 'Colors',
            children: [
              NeoColorPicker(
                label: 'Text',
                icon: Icons.format_color_text,
                selectedColor: textColor,
                colors: _textColors,
                onSelected: (color) =>
                    _controller.formatSelection(ColorAttribute(_hex(color))),
              ),
              NeoColorPicker(
                label: 'Highlight',
                icon: Icons.format_color_fill,
                selectedColor: highlightColor,
                colors: _highlightColors,
                onSelected: (color) => _controller.formatSelection(
                  BackgroundAttribute(_hex(color)),
                ),
              ),
            ],
          ),
        ];
        break;
      case _RibbonTab.styles:
        groups = [
          _ToolbarGroup(
            title: 'Typography',
            children: [
              _ToolDropdown(
                value: activeFont,
                tooltip: 'Font family',
                width: 150,
                items: _fontFamilies,
                onChanged: (value) {
                  if (value == null) return;
                  if (value == 'Default') {
                    _controller.formatSelection(
                      Attribute.clone(Attribute.font, null),
                    );
                  } else {
                    _controller.formatSelection(FontAttribute(value));
                  }
                },
              ),
              _ToolTextButton(
                label: activeSize,
                tooltip: 'Font size',
                onTap: _pickFontSize,
              ),
            ],
          ),
          _ToolbarGroup(
            title: 'Headings',
            children: [
              _ToolIconButton(
                icon: Icons.looks_one_outlined,
                active: _isAttrActive(Attribute.h1),
                tooltip: 'Heading 1',
                onTap: () => _applyHeader(Attribute.h1),
              ),
              _ToolIconButton(
                icon: Icons.looks_two_outlined,
                active: _isAttrActive(Attribute.h2),
                tooltip: 'Heading 2',
                onTap: () => _applyHeader(Attribute.h2),
              ),
              _ToolIconButton(
                icon: Icons.looks_3_outlined,
                active: _isAttrActive(Attribute.h3),
                tooltip: 'Heading 3',
                onTap: () => _applyHeader(Attribute.h3),
              ),
              _ToolTextButton(
                label: 'Normal',
                tooltip: 'Paragraph style',
                onTap: () => _applyHeader(null),
              ),
            ],
          ),
        ];
        break;
      case _RibbonTab.paragraph:
        groups = [
          _ToolbarGroup(
            title: 'Alignment',
            children: [
              _ToolIconButton(
                icon: Icons.format_align_left,
                active: _isAttrActive(Attribute.leftAlignment),
                tooltip: 'Align left',
                onTap: () =>
                    _controller.formatSelection(Attribute.leftAlignment),
              ),
              _ToolIconButton(
                icon: Icons.format_align_center,
                active: _isAttrActive(Attribute.centerAlignment),
                tooltip: 'Align center',
                onTap: () =>
                    _controller.formatSelection(Attribute.centerAlignment),
              ),
              _ToolIconButton(
                icon: Icons.format_align_right,
                active: _isAttrActive(Attribute.rightAlignment),
                tooltip: 'Align right',
                onTap: () =>
                    _controller.formatSelection(Attribute.rightAlignment),
              ),
              _ToolIconButton(
                icon: Icons.format_align_justify,
                active: _isAttrActive(Attribute.justifyAlignment),
                tooltip: 'Align justify',
                onTap: () =>
                    _controller.formatSelection(Attribute.justifyAlignment),
              ),
            ],
          ),
          _ToolbarGroup(
            title: 'Spacing & Indent',
            children: [
              _ToolDropdown(
                value: _lineSpacings.contains(double.tryParse(activeLineHeight))
                    ? activeLineHeight
                    : _lineSpacings.first.toString(),
                tooltip: 'Line spacing',
                width: 82,
                items: _lineSpacings.map((e) => e.toString()).toList(),
                onChanged: (value) {
                  final parsed = double.tryParse(value ?? '');
                  if (parsed != null) {
                    _controller.formatSelection(
                      LineHeightAttribute(lineHeight: parsed),
                    );
                  }
                },
              ),
              _ToolIconButton(
                icon: Icons.format_indent_increase,
                active: false,
                tooltip: 'Indent',
                onTap: () => _controller.indentSelection(true),
              ),
              _ToolIconButton(
                icon: Icons.format_indent_decrease,
                active: false,
                tooltip: 'Outdent',
                onTap: () => _controller.indentSelection(false),
              ),
            ],
          ),
        ];
        break;
      case _RibbonTab.insert:
        groups = [
          _ToolbarGroup(
            title: 'Lists',
            children: [
              _ToolIconButton(
                icon: Icons.format_list_bulleted,
                active: _isAttrActive(Attribute.ul),
                tooltip: 'Bulleted list',
                onTap: () => _controller.formatSelection(Attribute.ul),
              ),
              _ToolIconButton(
                icon: Icons.format_list_numbered,
                active: _isAttrActive(Attribute.ol),
                tooltip: 'Numbered list',
                onTap: () => _controller.formatSelection(Attribute.ol),
              ),
              _ToolIconButton(
                icon: Icons.checklist,
                active:
                    _isAttrActive(Attribute.unchecked) ||
                    _isAttrActive(Attribute.checked),
                tooltip: 'Checklist',
                onTap: () => _controller.formatSelection(Attribute.unchecked),
              ),
              _ToolIconButton(
                icon: Icons.format_quote,
                active: _isAttrActive(Attribute.blockQuote),
                tooltip: 'Quote',
                onTap: () => _controller.formatSelection(Attribute.blockQuote),
              ),
            ],
          ),
          _ToolbarGroup(
            title: 'Insert',
            children: [
              _ToolIconButton(
                icon: Icons.horizontal_rule,
                active: false,
                tooltip: 'Divider',
                onTap: _insertDivider,
              ),
              _ToolIconButton(
                icon: Icons.link,
                active: false,
                tooltip: 'Link',
                onTap: _insertLink,
              ),
            ],
          ),
        ];
        break;
    }

    return Container(
      height: 108,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.onSurface,
            width: 2,
          ),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: groups),
      ),
    );
  }

  Widget _buildEditorWorkspace(BuildContext context) {
    final accent = Theme.of(context).colorScheme.secondary;
    final workspaceBg = Theme.of(context).scaffoldBackgroundColor;
    final shellPadding = _focusMode ? 14.0 : 24.0;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBackground = isDark ? const Color(0xFF0A0A0A) : Colors.white;
    final pageBorder = isDark
        ? const Color(0xFF2F2F2F)
        : const Color(0xFFE0E0E0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final pageSize = _scaledPageSize();
        final pageWidth = pageSize.width;
        final pageHeight = pageSize.height;
        final horizontalPadding = _horizontalPagePadding(pageWidth);
        final verticalPadding = _verticalPagePadding(horizontalPadding);
        final viewportWidth = math.max(
          320.0,
          constraints.maxWidth - (shellPadding * 2),
        );

        return Container(
          width: double.infinity,
          color: workspaceBg,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: shellPadding),
            child: SizedBox(
              width: math.max(viewportWidth, pageWidth),
              child: SingleChildScrollView(
                padding: EdgeInsets.only(top: shellPadding, bottom: 40),
                child: Center(
                  child: Column(
                    children: [
                      if (_showRuler && !_focusMode)
                        _PageRuler(
                          width: pageWidth,
                          margin: horizontalPadding,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      if (_showRuler && !_focusMode) const SizedBox(height: 10),
                      Container(
                        width: pageWidth,
                        constraints: BoxConstraints(minHeight: pageHeight),
                        decoration: BoxDecoration(
                          color: pageBackground,
                          border: Border.all(color: pageBorder, width: 1),
                          boxShadow: _showPageShadow
                              ? const [
                                  BoxShadow(
                                    color: Color(0x26000000),
                                    offset: Offset(4, 4),
                                    blurRadius: 0,
                                  ),
                                ]
                              : null,
                        ),
                        child: Theme(
                          data: Theme.of(context).copyWith(
                            textSelectionTheme: TextSelectionThemeData(
                              cursorColor: accent,
                              selectionColor: accent.withValues(alpha: 0.35),
                              selectionHandleColor: accent,
                            ),
                          ),
                          child: DefaultTextStyle.merge(
                            style: TextStyle(
                              color: isDark ? Colors.white : Colors.black,
                            ),
                            child: AbsorbPointer(
                              absorbing: _mode.isView,
                              child: QuillEditor(
                                controller: _controller,
                                focusNode: _focusNode,
                                scrollController: _scrollController,
                                config: QuillEditorConfig(
                                  placeholder: 'Start typing...',
                                  scrollable: true,
                                  padding: EdgeInsets.fromLTRB(
                                    horizontalPadding,
                                    verticalPadding,
                                    horizontalPadding,
                                    verticalPadding,
                                  ),
                                  autoFocus: false,
                                  expands: false,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSidePanel(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Container(
      width: 300,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(left: BorderSide(color: fg, width: 2)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
      child: SingleChildScrollView(
        child: _PageSettingsControls(
          compact: false,
          pagePreset: _pagePreset,
          pageOrientation: _pageOrientation,
          marginPreset: _marginPreset,
          zoom: _zoom,
          showRuler: _showRuler,
          showPageShadow: _showPageShadow,
          focusMode: _focusMode,
          wordCount: _wordCount,
          pageCount: _estimatedPageCount,
          onPagePresetChanged: (value) => setState(() => _pagePreset = value),
          onPageOrientationChanged: (value) =>
              setState(() => _pageOrientation = value),
          onMarginPresetChanged: (value) =>
              setState(() => _marginPreset = value),
          onZoomChanged: (value) =>
              setState(() => _zoom = value.clamp(0.75, 1.5)),
          onShowRulerChanged: (value) => setState(() => _showRuler = value),
          onShowPageShadowChanged: (value) =>
              setState(() => _showPageShadow = value),
          onFocusModeChanged: (value) => setState(() => _focusMode = value),
        ),
      ),
    );
  }

  Widget _buildStatusBar(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final zoomLabel = '${(_zoom * 100).round()}%';
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(top: BorderSide(color: fg, width: 2)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${_pagePreset.label} • ${_pageOrientation.label} • ${_marginPreset.label} margins • $zoomLabel',
              style: GoogleFonts.spaceMono(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: fg.withValues(alpha: 0.78),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '$_characterCount chars',
            style: GoogleFonts.spaceMono(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wideLayout = MediaQuery.sizeOf(context).width >= 1180;

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _buildTopBar(context, wideLayout),
                if (_isFromDrive) _buildDriveSourceStrip(context),
                if (!_focusMode && _mode.isEdit) _buildRibbonTabs(context),
                if (!_focusMode && _mode.isEdit) _buildRibbonPanel(context),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(child: _buildEditorWorkspace(context)),
                      if (wideLayout && !_focusMode && _mode.isEdit)
                        _buildSidePanel(context),
                    ],
                  ),
                ),
                if (!_focusMode) _buildStatusBar(context),
              ],
            ),
            if (_loadingFromDrive)
              Positioned.fill(
                child: ColoredBox(
                  color: Theme.of(context).colorScheme.surface.withValues(
                    alpha: 0.85,
                  ),
                  child: const Center(
                    child: DriveLoadingPanel(label: 'LOADING FROM DRIVE…'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDriveSourceStrip(BuildContext context) {
    return DriveSourceStrip(loading: _loadingFromDrive);
  }
}

class _HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;

  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final accent = Theme.of(context).colorScheme.secondary;
    return Tooltip(
      message: tooltip,
      textStyle: GoogleFonts.spaceMono(fontSize: 10, color: Colors.white),
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          margin: const EdgeInsets.only(right: 4),
          decoration: BoxDecoration(
            color: active ? accent : Colors.transparent,
            border: Border.all(
              color: active ? accent : fg,
              width: active ? 2 : 1,
            ),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.5),
                      blurRadius: 10,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: Icon(icon, size: 18, color: active ? Colors.black : fg),
        ),
      ),
    );
  }
}

class _RibbonTabButton extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _RibbonTabButton({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final accent = Theme.of(context).colorScheme.secondary;
    return InkWell(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? accent : Colors.transparent,
          border: Border.all(color: fg, width: 1),
        ),
        child: Text(
          label,
          style: GoogleFonts.spaceMono(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: active ? Colors.black : fg,
          ),
        ),
      ),
    );
  }
}

class _ToolbarGroup extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _ToolbarGroup({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Container(
      margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      decoration: BoxDecoration(
        border: Border.all(color: fg.withValues(alpha: 0.45), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: GoogleFonts.spaceMono(
              fontSize: 9,
              fontWeight: FontWeight.bold,
              color: fg.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 6),
          Row(children: children),
        ],
      ),
    );
  }
}

class _ToolIconButton extends StatelessWidget {
  final IconData icon;
  final bool active;
  final String tooltip;
  final VoidCallback onTap;

  const _ToolIconButton({
    required this.icon,
    required this.active,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final accent = Theme.of(context).colorScheme.secondary;
    return Tooltip(
      message: tooltip,
      textStyle: GoogleFonts.spaceMono(fontSize: 10, color: Colors.white),
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          margin: const EdgeInsets.only(right: 6),
          decoration: BoxDecoration(
            color: active ? accent : Colors.transparent,
            border: Border.all(color: fg, width: 1),
          ),
          child: Icon(icon, size: 18, color: active ? Colors.black : fg),
        ),
      ),
    );
  }
}

class _ToolTextButton extends StatelessWidget {
  final String label;
  final String tooltip;
  final VoidCallback onTap;

  const _ToolTextButton({
    required this.label,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Tooltip(
      message: tooltip,
      textStyle: GoogleFonts.spaceMono(fontSize: 10, color: Colors.white),
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 56),
          height: 36,
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(border: Border.all(color: fg, width: 1)),
          alignment: Alignment.center,
          child: Text(
            label,
            style: GoogleFonts.spaceMono(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolDropdown extends StatelessWidget {
  final String value;
  final String tooltip;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  final double width;

  const _ToolDropdown({
    required this.value,
    required this.tooltip,
    required this.items,
    required this.onChanged,
    this.width = 130,
  });

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Tooltip(
      message: tooltip,
      textStyle: GoogleFonts.spaceMono(fontSize: 10, color: Colors.white),
      child: Container(
        width: width,
        height: 36,
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(border: Border.all(color: fg, width: 1)),
        child: DropdownButton<String>(
          value: items.contains(value) ? value : items.first,
          isExpanded: true,
          elevation: 1,
          underline: const SizedBox.shrink(),
          icon: Icon(Icons.arrow_drop_down, color: fg),
          style: GoogleFonts.spaceMono(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: fg,
          ),
          items: items
              .map(
                (item) => DropdownMenuItem(
                  value: item,
                  child: Text(item, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class NeoColorPicker extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color selectedColor;
  final List<Color> colors;
  final ValueChanged<Color> onSelected;

  const NeoColorPicker({
    super.key,
    required this.label,
    required this.icon,
    required this.selectedColor,
    required this.colors,
    required this.onSelected,
  });

  Future<void> _openPicker(BuildContext context) async {
    final button = context.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (button == null || overlay == null) return;

    final topLeft = button.localToGlobal(Offset.zero, ancestor: overlay);
    final bottomRight = button.localToGlobal(
      button.size.bottomRight(Offset.zero),
      ancestor: overlay,
    );

    final selected = await showMenu<Color>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromPoints(topLeft, bottomRight),
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem<Color>(
          enabled: false,
          child: SizedBox(
            width: 4 * 34.0,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: colors
                  .map(
                    (c) => _ColorSwatch(
                      color: c,
                      selected: c.toARGB32() == selectedColor.toARGB32(),
                      onTap: () => Navigator.of(context).pop(c),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
      ],
    );
    if (selected != null) onSelected(selected);
  }

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Tooltip(
      message: '$label Color',
      textStyle: GoogleFonts.spaceMono(fontSize: 10, color: Colors.white),
      child: InkWell(
        onTap: () => _openPicker(context),
        child: Container(
          height: 36,
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(border: Border.all(color: fg, width: 1)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 4),
              Text(
                label,
                style: GoogleFonts.spaceMono(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: fg,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: selectedColor,
                  border: Border.all(color: Colors.black, width: 1),
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.arrow_drop_down, size: 18, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _ColorSwatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: color,
          border: Border.all(
            color: selected
                ? Theme.of(context).colorScheme.secondary
                : Colors.black,
            width: selected ? 2 : 1,
          ),
        ),
      ),
    );
  }
}

class _PageSettingsControls extends StatelessWidget {
  final bool compact;
  final _PagePreset pagePreset;
  final _PageOrientation pageOrientation;
  final _PageMarginPreset marginPreset;
  final double zoom;
  final bool showRuler;
  final bool showPageShadow;
  final bool focusMode;
  final int wordCount;
  final int pageCount;
  final ValueChanged<_PagePreset> onPagePresetChanged;
  final ValueChanged<_PageOrientation> onPageOrientationChanged;
  final ValueChanged<_PageMarginPreset> onMarginPresetChanged;
  final ValueChanged<double> onZoomChanged;
  final ValueChanged<bool> onShowRulerChanged;
  final ValueChanged<bool> onShowPageShadowChanged;
  final ValueChanged<bool> onFocusModeChanged;

  const _PageSettingsControls({
    required this.compact,
    required this.pagePreset,
    required this.pageOrientation,
    required this.marginPreset,
    required this.zoom,
    required this.showRuler,
    required this.showPageShadow,
    required this.focusMode,
    required this.wordCount,
    required this.pageCount,
    required this.onPagePresetChanged,
    required this.onPageOrientationChanged,
    required this.onMarginPresetChanged,
    required this.onZoomChanged,
    required this.onShowRulerChanged,
    required this.onShowPageShadowChanged,
    required this.onFocusModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final accent = Theme.of(context).colorScheme.secondary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.settings_outlined, size: 18, color: fg),
            const SizedBox(width: 6),
            Text(
              'PAGE SETTINGS',
              style: GoogleFonts.bebasNeue(
                fontSize: compact ? 24 : 28,
                letterSpacing: 2,
                color: fg,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _SettingsLabel(text: 'Paper size'),
        const SizedBox(height: 6),
        DropdownButtonFormField<_PagePreset>(
          initialValue: pagePreset,
          isDense: true,
          decoration: _settingsDecoration(context),
          items: _PagePreset.values
              .map(
                (preset) => DropdownMenuItem(
                  value: preset,
                  child: Text(
                    preset.label,
                    style: GoogleFonts.spaceMono(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: fg,
                    ),
                  ),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) onPagePresetChanged(value);
          },
        ),
        const SizedBox(height: 10),
        _SettingsLabel(text: 'Orientation'),
        const SizedBox(height: 6),
        Row(
          children: _PageOrientation.values
              .map(
                (orientation) => Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: orientation == _PageOrientation.portrait ? 6 : 0,
                    ),
                    child: _SegmentToggle(
                      label: orientation.label,
                      active: pageOrientation == orientation,
                      onTap: () => onPageOrientationChanged(orientation),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 10),
        _SettingsLabel(text: 'Margins'),
        const SizedBox(height: 6),
        DropdownButtonFormField<_PageMarginPreset>(
          initialValue: marginPreset,
          isDense: true,
          decoration: _settingsDecoration(context),
          items: _PageMarginPreset.values
              .map(
                (preset) => DropdownMenuItem(
                  value: preset,
                  child: Text(
                    preset.label,
                    style: GoogleFonts.spaceMono(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: fg,
                    ),
                  ),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) onMarginPresetChanged(value);
          },
        ),
        const SizedBox(height: 10),
        _SettingsLabel(text: 'Zoom'),
        const SizedBox(height: 4),
        Row(
          children: [
            _MiniSquareButton(
              icon: Icons.remove,
              onTap: () => onZoomChanged(zoom - 0.05),
            ),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 7,
                  ),
                  overlayShape: SliderComponentShape.noOverlay,
                ),
                child: Slider(
                  min: 0.75,
                  max: 1.5,
                  value: zoom.clamp(0.75, 1.5),
                  activeColor: accent,
                  inactiveColor: fg.withValues(alpha: 0.25),
                  onChanged: onZoomChanged,
                ),
              ),
            ),
            _MiniSquareButton(
              icon: Icons.add,
              onTap: () => onZoomChanged(zoom + 0.05),
            ),
            const SizedBox(width: 6),
            Text(
              '${(zoom * 100).round()}%',
              style: GoogleFonts.spaceMono(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: fg,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _SettingsSwitchRow(
          label: 'Show ruler',
          value: showRuler,
          onChanged: onShowRulerChanged,
        ),
        _SettingsSwitchRow(
          label: 'Page shadow',
          value: showPageShadow,
          onChanged: onShowPageShadowChanged,
        ),
        _SettingsSwitchRow(
          label: 'Focus mode',
          value: focusMode,
          onChanged: onFocusModeChanged,
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            border: Border.all(color: fg.withValues(alpha: 0.35), width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Document Stats',
                style: GoogleFonts.spaceMono(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: fg.withValues(alpha: 0.75),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$wordCount words • $pageCount pages',
                style: GoogleFonts.spaceMono(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  InputDecoration _settingsDecoration(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return InputDecoration(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: fg, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: fg, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: fg, width: 2),
      ),
    );
  }
}

class _SettingsLabel extends StatelessWidget {
  final String text;

  const _SettingsLabel({required this.text});

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Text(
      text.toUpperCase(),
      style: GoogleFonts.spaceMono(
        fontSize: 10,
        fontWeight: FontWeight.bold,
        color: fg.withValues(alpha: 0.72),
      ),
    );
  }
}

class _SegmentToggle extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _SegmentToggle({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final accent = Theme.of(context).colorScheme.secondary;
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? accent : Colors.transparent,
          border: Border.all(color: fg, width: 1),
        ),
        child: Text(
          label,
          style: GoogleFonts.spaceMono(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: active ? Colors.black : fg,
          ),
        ),
      ),
    );
  }
}

class _MiniSquareButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _MiniSquareButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return InkWell(
      onTap: onTap,
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(border: Border.all(color: fg, width: 1)),
        child: Icon(icon, size: 14, color: fg),
      ),
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SettingsSwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: GoogleFonts.spaceMono(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ),
        Switch.adaptive(value: value, onChanged: onChanged),
      ],
    );
  }
}

class _PageRuler extends StatelessWidget {
  final double width;
  final double margin;
  final Color color;

  const _PageRuler({
    required this.width,
    required this.margin,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: width,
      height: 28,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161616) : const Color(0xFFFCFCFC),
        border: Border.all(
          color: isDark ? const Color(0xFF2F2F2F) : const Color(0xFFE5E5E5),
          width: 1,
        ),
      ),
      child: CustomPaint(
        painter: _RulerPainter(
          color: color,
          leftMargin: margin,
          rightMargin: margin,
        ),
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  final Color color;
  final double leftMargin;
  final double rightMargin;

  const _RulerPainter({
    required this.color,
    required this.leftMargin,
    required this.rightMargin,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    final marginPaint = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..strokeWidth = 1.5;

    canvas.drawLine(
      Offset(0, size.height - 1),
      Offset(size.width, size.height - 1),
      linePaint,
    );

    for (double x = 0; x <= size.width; x += 16) {
      final major = (x % 80).abs() < 0.001;
      final medium = (x % 40).abs() < 0.001;
      final tick = major ? 10.0 : (medium ? 7.0 : 4.0);
      canvas.drawLine(
        Offset(x, size.height - 1),
        Offset(x, size.height - 1 - tick),
        linePaint,
      );
    }

    final right = math.max(0.0, size.width - rightMargin);
    canvas.drawLine(
      Offset(leftMargin, size.height - 1),
      Offset(leftMargin, 2),
      marginPaint,
    );
    canvas.drawLine(
      Offset(right, size.height - 1),
      Offset(right, 2),
      marginPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RulerPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.leftMargin != leftMargin ||
        oldDelegate.rightMargin != rightMargin;
  }
}

const _textColors = <Color>[
  Colors.black,
  Colors.white,
  Colors.red,
  Colors.blue,
  Colors.green,
  Colors.yellow,
  Colors.orange,
  Colors.purple,
  Colors.pink,
  Colors.cyan,
  Colors.brown,
  Colors.grey,
];

const _highlightColors = <Color>[
  Color(0xFFFFFF00),
  Color(0xFF00FFFF),
  Color(0xFFFFA500),
  Color(0xFF90EE90),
  Color(0xFFFFC0CB),
  Color(0xFFD8BFD8),
  Color(0xFFD3D3D3),
  Color(0xFFADD8E6),
];
