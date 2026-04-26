import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../config/constants.dart';
import '../../models/app_type.dart';
import '../../models/editor_mode.dart';
import '../../models/slide_data.dart';
import '../../providers/auth_provider.dart';
import '../../providers/drive_link_provider.dart';
import '../../providers/files_provider.dart';
import '../../providers/slides_provider.dart';
import '../../services/drive_service.dart';
import '../../widgets/drive_loading_panel.dart';
import '../../widgets/neo_button.dart';

class SlidesEditorScreen extends ConsumerStatefulWidget {
  final String fileId;
  final String? fileName;
  final EditorMode mode;

  const SlidesEditorScreen({
    super.key,
    required this.fileId,
    this.fileName,
    this.mode = EditorMode.view,
  });

  @override
  ConsumerState<SlidesEditorScreen> createState() => _SlidesEditorScreenState();
}

class _SlidesEditorScreenState extends ConsumerState<SlidesEditorScreen> {
  late EditorMode _mode;
  String? _selectedElementId;
  String? _editingElementId;
  late TextEditingController _titleController;
  late TextEditingController _notesController;
  late TextEditingController _inlineTextController;
  bool _saving = false;
  bool _titleEditing = false;
  bool _notesOpen = true;
  bool _loadingFromDrive = false;
  bool _isFromDrive = false;

  @override
  void initState() {
    super.initState();
    _mode = widget.mode;
    _titleController = TextEditingController();
    _notesController = TextEditingController();
    _inlineTextController = TextEditingController();
    final looksLikeDriveId = RegExp(
      r'^[a-zA-Z0-9_\-]{20,}$',
    ).hasMatch(widget.fileId);
    _isFromDrive = looksLikeDriveId;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final hasLocal = ref.read(slidesProvider).containsKey(widget.fileId);
      final data = ref
          .read(slidesProvider.notifier)
          .getOrCreate(widget.fileId, name: widget.fileName);
      _titleController.text = data.name;
      _notesController.text = data.currentSlide.speakerNotes;
      if (mounted) setState(() {});

      if (looksLikeDriveId && !hasLocal) {
        await _loadFromDrive();
      }
    });
  }

  Future<void> _loadFromDrive() async {
    setState(() => _loadingFromDrive = true);
    try {
      final texts = await ref
          .read(driveServiceProvider)
          .importSlideTexts(widget.fileId);
      if (!mounted) return;

      // Replace the deck with one Slide per imported text block.
      final replacement = texts.isEmpty ? [''] : texts;
      _data.slides
        ..clear()
        ..addAll(
          List.generate(replacement.length, (i) {
            final body = replacement[i];
            final lines = body
                .split('\n')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList();
            final title = lines.isNotEmpty ? lines.first : 'Slide ${i + 1}';
            final rest = lines.length > 1 ? lines.sublist(1).join('\n') : '';
            return Slide(
              id: 'slide_${DateTime.now().millisecondsSinceEpoch}_$i',
              backgroundColor: _data.theme.background,
              layout: rest.isEmpty ? 'title' : 'titleContent',
              elements: [
                SlideElement(
                  id: 'title_$i',
                  type: SlideElementType.text,
                  position: const Offset(0.06, 0.08),
                  size: const Size(0.88, 0.18),
                  style: SlideElementStyle(
                    text: title,
                    fontSize: rest.isEmpty ? 56 : 36,
                    bold: true,
                    fontFamily: 'Bebas Neue',
                    textAlign: rest.isEmpty
                        ? TextAlign.center
                        : TextAlign.left,
                    textColor: _data.theme.text,
                  ),
                ),
                if (rest.isNotEmpty)
                  SlideElement(
                    id: 'body_$i',
                    type: SlideElementType.text,
                    position: const Offset(0.06, 0.32),
                    size: const Size(0.88, 0.6),
                    style: SlideElementStyle(
                      text: rest,
                      fontSize: 18,
                      textColor: _data.theme.text,
                    ),
                  ),
              ],
            );
          }),
        );
      _data.currentSlideIndex = 0;
      ref.read(slidesProvider.notifier).update(widget.fileId, _data);
      await ref
          .read(driveLinkProvider.notifier)
          .link(
            type: AppType.slides,
            localId: widget.fileId,
            driveId: widget.fileId,
          );
      _notesController.text = _currentSlide.speakerNotes;
      if (mounted) setState(() {});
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

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    _inlineTextController.dispose();
    super.dispose();
  }

  PresentationData get _data =>
      ref.read(slidesProvider)[widget.fileId] ??
      ref.read(slidesProvider.notifier).getOrCreate(widget.fileId);

  Slide get _currentSlide => _data.currentSlide;

  SlideElement? get _selectedElement {
    if (_selectedElementId == null) return null;
    try {
      return _currentSlide.elements.firstWhere(
        (e) => e.id == _selectedElementId,
      );
    } catch (_) {
      return null;
    }
  }

  void _selectSlide(int index) {
    setState(() {
      _data.currentSlideIndex = index;
      _selectedElementId = null;
      _notesController.text = _currentSlide.speakerNotes;
    });
    ref.read(slidesProvider.notifier).update(widget.fileId, _data);
  }

  void _addSlide() {
    if (_mode.isView) return;
    _data.slides.add(
      Slide(
        id: 'slide_${DateTime.now().millisecondsSinceEpoch}',
        backgroundColor: _data.theme.background,
        layout: 'blank',
      ),
    );
    setState(() => _data.currentSlideIndex = _data.slides.length - 1);
    ref.read(slidesProvider.notifier).update(widget.fileId, _data);
    _markSaving();
  }

  void _duplicateSlide() {
    if (_mode.isView) return;
    final slide = _currentSlide;
    final dup = Slide(
      id: 'slide_${DateTime.now().millisecondsSinceEpoch}',
      backgroundColor: slide.backgroundColor,
      layout: slide.layout,
      speakerNotes: slide.speakerNotes,
      elements: slide.elements
          .map(
            (e) => SlideElement(
              id: '${e.id}_copy${DateTime.now().millisecondsSinceEpoch}',
              type: e.type,
              position: e.position,
              size: e.size,
              rotation: e.rotation,
              style: e.style,
            ),
          )
          .toList(),
    );
    _data.slides.insert(_data.currentSlideIndex + 1, dup);
    setState(() => _data.currentSlideIndex++);
    _markSaving();
  }

  void _deleteSlide() {
    if (_mode.isView || _data.slides.length <= 1) return;
    _data.slides.removeAt(_data.currentSlideIndex);
    setState(() {
      _data.currentSlideIndex = (_data.currentSlideIndex - 1).clamp(
        0,
        _data.slides.length - 1,
      );
      _selectedElementId = null;
    });
    _markSaving();
  }

  void _addTextElement() {
    if (_mode.isView) return;
    final newEl = SlideElement(
      id: 'el_${DateTime.now().millisecondsSinceEpoch}',
      type: SlideElementType.text,
      position: const Offset(0.2, 0.4),
      size: const Size(0.6, 0.15),
      style: SlideElementStyle(
        text: 'New text',
        fontSize: 24,
        textColor: _data.theme.text,
      ),
    );
    setState(() {
      _currentSlide.elements.add(newEl);
      _selectedElementId = newEl.id;
    });
    _markSaving();
  }

  void _addShapeElement(String shape) {
    if (_mode.isView) return;
    final newEl = SlideElement(
      id: 'el_${DateTime.now().millisecondsSinceEpoch}',
      type: SlideElementType.shape,
      position: const Offset(0.3, 0.3),
      size: const Size(0.4, 0.3),
      style: SlideElementStyle(
        shapeType: shape,
        fillColor: _data.theme.accent,
        borderColor: _data.theme.text,
      ),
    );
    setState(() {
      _currentSlide.elements.add(newEl);
      _selectedElementId = newEl.id;
    });
    _markSaving();
  }

  void _addImageElement() {
    if (_mode.isView) return;
    final newEl = SlideElement(
      id: 'el_${DateTime.now().millisecondsSinceEpoch}',
      type: SlideElementType.image,
      position: const Offset(0.25, 0.3),
      size: const Size(0.5, 0.4),
      style: const SlideElementStyle(),
    );
    setState(() {
      _currentSlide.elements.add(newEl);
      _selectedElementId = newEl.id;
    });
    _markSaving();
  }

  void _deleteSelectedElement() {
    if (_mode.isView || _selectedElementId == null) return;
    _currentSlide.elements.removeWhere((e) => e.id == _selectedElementId);
    setState(() => _selectedElementId = null);
    _markSaving();
  }

  void _updateElement(SlideElement element, void Function(SlideElement) fn) {
    if (_mode.isView) return;
    fn(element);
    ref.read(slidesProvider.notifier).update(widget.fileId, _data);
    setState(() {});
    _markSaving();
  }

  /// Returns a [TextStyle] using [fontFamily] from Google Fonts.
  /// Falls back to Space Mono if the font name is not known to the package.
  static TextStyle _safeGetFont(
    String fontFamily, {
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    TextDecoration? decoration,
    Color? color,
  }) {
    try {
      return GoogleFonts.getFont(
        fontFamily,
        fontSize: fontSize,
        fontWeight: fontWeight,
        fontStyle: fontStyle,
        decoration: decoration,
        color: color,
      );
    } catch (_) {
      return GoogleFonts.spaceMono(
        fontSize: fontSize,
        fontWeight: fontWeight,
        fontStyle: fontStyle,
        decoration: decoration,
        color: color,
      );
    }
  }

  void _bringForward() {
    if (_selectedElementId == null) return;
    final list = _currentSlide.elements;
    final idx = list.indexWhere((e) => e.id == _selectedElementId);
    if (idx >= 0 && idx < list.length - 1) {
      final el = list.removeAt(idx);
      list.insert(idx + 1, el);
      setState(() {});
      _markSaving();
    }
  }

  void _sendBack() {
    if (_selectedElementId == null) return;
    final list = _currentSlide.elements;
    final idx = list.indexWhere((e) => e.id == _selectedElementId);
    if (idx > 0) {
      final el = list.removeAt(idx);
      list.insert(idx - 1, el);
      setState(() {});
      _markSaving();
    }
  }

  void _applyTheme(SlideTheme theme) {
    if (_mode.isView) return;
    _data.theme = theme;
    for (final s in _data.slides) {
      s.backgroundColor = theme.background;
    }
    setState(() {});
    _markSaving();
  }

  Future<void> _markSaving() async {
    setState(() => _saving = true);
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    setState(() => _saving = false);
  }

  Future<void> _confirmTitle() async {
    final newName = _titleController.text.trim();
    if (newName.isNotEmpty) {
      ref.read(slidesProvider.notifier).rename(widget.fileId, newName);
    }
    setState(() => _titleEditing = false);
    _markSaving();
  }

  void _toggleMode() {
    setState(() {
      _mode = _mode.isView ? EditorMode.edit : EditorMode.view;
      _selectedElementId = null;
    });
  }

  void _startPresent() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _PresentMode(data: _data),
        fullscreenDialog: true,
      ),
    );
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
      final existingDriveId = ref
          .read(driveLinkProvider.notifier)
          .driveIdFor(AppType.slides, widget.fileId);
      final driveFile = await ref
          .read(driveServiceProvider)
          .backupSlide(name: _data.name, driveFileId: existingDriveId);
      await ref
          .read(driveLinkProvider.notifier)
          .link(
            type: AppType.slides,
            localId: widget.fileId,
            driveId: driveFile.id,
          );
      ref.invalidate(filesProvider(AppType.slides));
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
    ref.watch(slidesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final width = MediaQuery.sizeOf(context).width;
    final showThumbPanel = width >= 600;
    final user = ref.watch(currentUserProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      floatingActionButton: !showThumbPanel && _mode.isEdit
          ? FloatingActionButton.small(
              backgroundColor: Theme.of(context).colorScheme.secondary,
              onPressed: _addSlide,
              child: const Icon(Icons.add, color: Colors.black),
            )
          : null,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _buildAppBar(border, user),
                if (_isFromDrive)
                  DriveSourceStrip(loading: _loadingFromDrive),
                if (_mode.isEdit) _buildToolbar(border),
                Expanded(
                  child: Row(
                    children: [
                      if (showThumbPanel)
                        _buildThumbnailPanel(border)
                      else
                        const SizedBox.shrink(),
                      Expanded(child: _buildSlideCanvas()),
                    ],
                  ),
                ),
                // Bottom thumbnail strip for narrow screens
                if (!showThumbPanel) _buildBottomThumbStrip(border),
                _buildSpeakerNotes(border),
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
                      label: 'LOADING SLIDES FROM DRIVE…',
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(Color border, dynamic user) {
    final fg = Theme.of(context).colorScheme.onSurface;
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
            onPressed: () {
              ref.read(slidesProvider.notifier).update(widget.fileId, _data);
              context.pop();
            },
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
                              ? 'Untitled Presentation'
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
          NeoButton(
            label: 'PRESENT',
            icon: Icons.play_arrow,
            variant: NeoButtonVariant.accent,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            onPressed: _startPresent,
          ),
          const SizedBox(width: 4),
          if (_mode.isView)
            NeoButton(
              label: 'EDIT',
              variant: NeoButtonVariant.primary,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              onPressed: _toggleMode,
            ),
          const SizedBox(width: 4),
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: Icon(Icons.more_vert, color: fg),
            color: Theme.of(context).colorScheme.surface,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.zero,
            ),
            onSelected: (v) {
              if (v == 'backup') {
                unawaited(_backupToDrive());
              } else if (v == 'share') {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Share (mock)')));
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
              PopupMenuItem(
                value: 'share',
                child: Text(
                  'Share',
                  style: GoogleFonts.spaceMono(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar(Color border) {
    final selected = _selectedElement;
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
              icon: Icons.text_fields,
              tooltip: 'Add text',
              onTap: _addTextElement,
            ),
            _shapeMenuBtn(),
            _toolBtn(
              icon: Icons.image_outlined,
              tooltip: 'Add image',
              onTap: _addImageElement,
            ),
            _divider(),
            if (selected != null && selected.type == SlideElementType.text) ...[
              _toolBtn(
                icon: Icons.format_bold,
                active: selected.style.bold,
                onTap: () => _updateElement(selected, (e) {
                  e.style = e.style.copyWith(bold: !e.style.bold);
                }),
              ),
              _toolBtn(
                icon: Icons.format_italic,
                active: selected.style.italic,
                onTap: () => _updateElement(selected, (e) {
                  e.style = e.style.copyWith(italic: !e.style.italic);
                }),
              ),
              _toolBtn(
                icon: Icons.format_underline,
                active: selected.style.underline,
                onTap: () => _updateElement(selected, (e) {
                  e.style = e.style.copyWith(underline: !e.style.underline);
                }),
              ),
              _toolBtn(
                icon: Icons.format_align_left,
                active: selected.style.textAlign == TextAlign.left,
                onTap: () => _updateElement(selected, (e) {
                  e.style = e.style.copyWith(textAlign: TextAlign.left);
                }),
              ),
              _toolBtn(
                icon: Icons.format_align_center,
                active: selected.style.textAlign == TextAlign.center,
                onTap: () => _updateElement(selected, (e) {
                  e.style = e.style.copyWith(textAlign: TextAlign.center);
                }),
              ),
              _toolBtn(
                icon: Icons.format_align_right,
                active: selected.style.textAlign == TextAlign.right,
                onTap: () => _updateElement(selected, (e) {
                  e.style = e.style.copyWith(textAlign: TextAlign.right);
                }),
              ),
              _colorBtn(
                icon: Icons.format_color_text,
                tooltip: 'Text color',
                activeColor: selected.style.textColor,
                palette: const [
                  Colors.black,
                  Colors.white,
                  Colors.red,
                  Colors.blue,
                  Colors.green,
                  Color(0xFFFFE500),
                  Colors.orange,
                  Colors.purple,
                ],
                onPick: (c) => _updateElement(selected, (e) {
                  e.style = e.style.copyWith(textColor: c ?? Colors.black);
                }),
              ),
              _fontPickerBtn(selected),
              _divider(),
            ],
            if (selected != null &&
                selected.type == SlideElementType.shape) ...[
              _colorBtn(
                icon: Icons.format_color_fill,
                tooltip: 'Fill',
                activeColor: selected.style.fillColor,
                palette: const [
                  Color(0xFFFFE500),
                  Colors.red,
                  Colors.blue,
                  Colors.green,
                  Colors.black,
                  Colors.white,
                ],
                onPick: (c) => _updateElement(selected, (e) {
                  e.style = e.style.copyWith(
                    fillColor: c ?? Colors.transparent,
                  );
                }),
              ),
              _divider(),
            ],
            if (selected != null) ...[
              _toolBtn(
                icon: Icons.flip_to_front,
                tooltip: 'Bring forward',
                onTap: _bringForward,
              ),
              _toolBtn(
                icon: Icons.flip_to_back,
                tooltip: 'Send back',
                onTap: _sendBack,
              ),
              _toolBtn(
                icon: Icons.delete_outline,
                tooltip: 'Delete element',
                onTap: _deleteSelectedElement,
              ),
              _divider(),
            ],
            _toolBtn(
              icon: Icons.add_to_photos_outlined,
              tooltip: 'Duplicate slide',
              onTap: _duplicateSlide,
            ),
            _toolBtn(
              icon: Icons.delete_sweep_outlined,
              tooltip: 'Delete slide',
              onTap: _deleteSlide,
            ),
            _divider(),
            _themeBtn(),
          ],
        ),
      ),
    );
  }

  Widget _shapeMenuBtn() {
    final fg = Theme.of(context).colorScheme.onSurface;
    return PopupMenuButton<String>(
      tooltip: 'Add shape',
      position: PopupMenuPosition.under,
      color: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      onSelected: _addShapeElement,
      itemBuilder: (_) => [
        for (final s in ['rectangle', 'circle', 'triangle', 'arrow', 'star'])
          PopupMenuItem(
            value: s,
            child: Text(
              s.toUpperCase(),
              style: GoogleFonts.spaceMono(
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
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
            Icon(Icons.category, size: 14, color: fg),
            const Positioned(
              right: 1,
              bottom: 1,
              child: Icon(Icons.arrow_drop_down, size: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _themeBtn() {
    final fg = Theme.of(context).colorScheme.onSurface;
    return PopupMenuButton<SlideTheme>(
      tooltip: 'Theme',
      position: PopupMenuPosition.under,
      color: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      onSelected: _applyTheme,
      itemBuilder: (_) => [
        for (final t in slideThemes)
          PopupMenuItem(
            value: t,
            child: Row(
              children: [
                Container(width: 18, height: 18, color: t.background),
                const SizedBox(width: 8),
                Text(
                  t.name,
                  style: GoogleFonts.spaceMono(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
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
            Icon(Icons.palette_outlined, size: 14, color: fg),
            const SizedBox(width: 4),
            Text(
              _data.theme.name.toUpperCase(),
              style: GoogleFonts.spaceMono(
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.arrow_drop_down, size: 14, color: fg),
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
    required Color activeColor,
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
          for (final c in palette)
            PopupMenuItem<Color?>(
              value: c,
              child: Container(width: 24, height: 24, color: c),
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
                child: Container(height: 4, color: activeColor),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Google Fonts picker ──────────────────────────────────────────────────

  static const _googleFonts = [
    'Space Mono',
    'Bebas Neue',
    'Inter',
    'Roboto',
    'Outfit',
    'Lato',
    'Poppins',
    'Montserrat',
    'Oswald',
    'Raleway',
    'Nunito',
    'Playfair Display',
    'Merriweather',
    'Ubuntu',
    'Open Sans',
    'Source Code Pro',
    'Fira Code',
    'Dancing Script',
    'Pacifico',
    'Lobster',
    'Anton',
    'Righteous',
    'Permanent Marker',
    'Caveat',
    'Satisfy',
    'Abril Fatface',
    'Cinzel',
    'Exo 2',
    'Quicksand',
    'Josefin Sans',
  ];

  Widget _fontPickerBtn(SlideElement selected) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final currentFont = selected.style.fontFamily;
    return Tooltip(
      message: 'Font',
      child: InkWell(
        onTap: () => _showFontPicker(selected),
        child: Container(
          height: 32,
          constraints: const BoxConstraints(minWidth: 72, maxWidth: 120),
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(border: Border.all(color: fg, width: 1)),
          child: Center(
            child: Text(
              currentFont,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.spaceMono(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showFontPicker(SlideElement el) async {
    final fg = Theme.of(context).colorScheme.onSurface;
    final border = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkBorder
        : AppColors.lightBorder;
    String filter = '';
    String? chosen;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: Border(top: BorderSide(color: fg, width: 2)),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final visible = _googleFonts
              .where((f) => f.toLowerCase().contains(filter.toLowerCase()))
              .toList();
          return SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.6,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: border, width: 2)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          autofocus: true,
                          decoration: InputDecoration(
                            hintText: 'Search fonts\u2026',
                            hintStyle: GoogleFonts.spaceMono(fontSize: 12),
                            prefixIcon: const Icon(Icons.search, size: 18),
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.zero,
                              borderSide: BorderSide(color: border),
                            ),
                          ),
                          onChanged: (v) => setModal(() => filter = v),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: visible.length,
                    itemBuilder: (_, i) {
                      final font = visible[i];
                      final isActive = font == el.style.fontFamily;
                      return ListTile(
                        selected: isActive,
                        selectedTileColor: Theme.of(
                          context,
                        ).colorScheme.secondary.withValues(alpha: 0.15),
                        title: Text(
                          font,
                          style: GoogleFonts.getFont(
                            font,
                            fontSize: 16,
                            color: fg,
                          ),
                        ),
                        trailing: isActive
                            ? const Icon(Icons.check, size: 16)
                            : null,
                        onTap: () {
                          chosen = font;
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (chosen != null) {
      _updateElement(el, (e) {
        e.style = e.style.copyWith(fontFamily: chosen);
      });
    }
  }

  Widget _buildThumbnailPanel(Color border) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final accent = Theme.of(context).colorScheme.secondary;
    return Container(
      width: 180,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(right: BorderSide(color: border, width: 2)),
      ),
      child: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(8),
              itemCount: _data.slides.length,
              itemBuilder: (_, i) {
                final isActive = i == _data.currentSlideIndex;
                return GestureDetector(
                  onTap: () => _selectSlide(i),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: isActive ? accent : border,
                        width: isActive ? 3 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AspectRatio(
                          aspectRatio: 16 / 9,
                          child: _SlideThumbnail(slide: _data.slides[i]),
                        ),
                        Container(
                          height: 18,
                          color: isActive ? accent : Colors.transparent,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '${i + 1}',
                            style: GoogleFonts.spaceMono(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: isActive ? Colors.black : fg,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (_mode.isEdit)
            Padding(
              padding: const EdgeInsets.all(8),
              child: NeoButton(
                label: '+ NEW SLIDE',
                fullWidth: true,
                variant: NeoButtonVariant.secondary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                onPressed: _addSlide,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSlideCanvas() {
    return GestureDetector(
      onTap: () {
        if (_editingElementId != null) return;
        setState(() => _selectedElementId = null);
      },
      child: InteractiveViewer(
        minScale: 0.3,
        maxScale: 4.0,
        child: Container(
          color: const Color(0xFFE0E0E0),
          padding: const EdgeInsets.all(16),
          child: Center(
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final canvasSize = Size(
                    constraints.maxWidth,
                    constraints.maxHeight,
                  );
                  return Container(
                    decoration: BoxDecoration(
                      color: _currentSlide.backgroundColor,
                      border: Border.all(color: Colors.black, width: 2),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black26,
                          offset: Offset(6, 6),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        for (final el in _currentSlide.elements)
                          _buildElement(el, canvasSize),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildElement(SlideElement el, Size canvasSize) {
    final isSelected = _selectedElementId == el.id;
    final isEditing = _editingElementId == el.id;
    final left = el.position.dx * canvasSize.width;
    final top = el.position.dy * canvasSize.height;
    final w = el.size.width * canvasSize.width;
    final h = el.size.height * canvasSize.height;
    final accent = Theme.of(context).colorScheme.secondary;

    Widget content;
    if (isEditing && el.type == SlideElementType.text) {
      // Inline text editor
      content = Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(border: Border.all(color: accent, width: 2)),
        child: TextField(
          controller: _inlineTextController,
          autofocus: true,
          maxLines: null,
          expands: true,
          textAlignVertical: TextAlignVertical.top,
          style: _safeGetFont(
            el.style.fontFamily,
            fontSize: el.style.fontSize,
            fontWeight: el.style.bold ? FontWeight.bold : FontWeight.normal,
            fontStyle: el.style.italic ? FontStyle.italic : FontStyle.normal,
            decoration: el.style.underline
                ? TextDecoration.underline
                : TextDecoration.none,
            color: el.style.textColor,
          ),
          textAlign: el.style.textAlign,
          decoration: const InputDecoration(
            border: InputBorder.none,
            isDense: true,
            contentPadding: EdgeInsets.zero,
          ),
          onTapOutside: (_) {
            _updateElement(
              el,
              (e) =>
                  e.style = e.style.copyWith(text: _inlineTextController.text),
            );
            setState(() => _editingElementId = null);
          },
        ),
      );
    } else {
      switch (el.type) {
        case SlideElementType.text:
          content = _buildTextEl(el);
          break;
        case SlideElementType.shape:
          content = _buildShapeEl(el);
          break;
        case SlideElementType.image:
          content = _buildImageEl(el);
          break;
        case SlideElementType.table:
          content = const SizedBox.shrink();
          break;
      }
    }

    return Positioned(
      left: left,
      top: top,
      width: w,
      height: h,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          GestureDetector(
            onTap: () {
              if (_mode.isEdit) {
                setState(() {
                  _selectedElementId = el.id;
                  _editingElementId = null;
                });
              }
            },
            onDoubleTap: _mode.isEdit && el.type == SlideElementType.text
                ? () {
                    _inlineTextController.text = el.style.text;
                    setState(() {
                      _selectedElementId = el.id;
                      _editingElementId = el.id;
                    });
                  }
                : null,
            onPanUpdate: _mode.isEdit && !isEditing
                ? (details) {
                    _updateElement(el, (e) {
                      e.position = Offset(
                        (e.position.dx + details.delta.dx / canvasSize.width)
                            .clamp(0.0, 1.0 - e.size.width),
                        (e.position.dy + details.delta.dy / canvasSize.height)
                            .clamp(0.0, 1.0 - e.size.height),
                      );
                    });
                  }
                : null,
            child: Container(
              decoration: BoxDecoration(
                border: isSelected && !isEditing
                    ? Border.all(color: accent, width: 2)
                    : null,
              ),
              child: content,
            ),
          ),
          // Resize handles
          if (isSelected && _mode.isEdit && !isEditing)
            ..._buildResizeHandles(el, canvasSize),
        ],
      ),
    );
  }

  Widget _buildTextEl(SlideElement el) {
    final s = el.style;
    return Container(
      padding: const EdgeInsets.all(6),
      alignment: _alignmentForText(s.textAlign),
      child: Text(
        s.text,
        textAlign: s.textAlign,
        softWrap: true,
        overflow: TextOverflow.visible,
        style: _safeGetFont(
          s.fontFamily,
          fontSize: s.fontSize,
          fontWeight: s.bold ? FontWeight.bold : FontWeight.normal,
          fontStyle: s.italic ? FontStyle.italic : FontStyle.normal,
          decoration: s.underline
              ? TextDecoration.underline
              : TextDecoration.none,
          color: s.textColor,
        ),
      ),
    );
  }

  Alignment _alignmentForText(TextAlign t) {
    switch (t) {
      case TextAlign.center:
        return Alignment.center;
      case TextAlign.right:
        return Alignment.centerRight;
      default:
        return Alignment.centerLeft;
    }
  }

  Widget _buildShapeEl(SlideElement el) {
    final s = el.style;
    switch (s.shapeType) {
      case 'circle':
        return Container(
          decoration: BoxDecoration(
            color: s.fillColor,
            shape: BoxShape.circle,
            border: Border.all(color: s.borderColor, width: s.borderWidth),
          ),
        );
      case 'triangle':
        return CustomPaint(
          painter: _TrianglePainter(s.fillColor, s.borderColor, s.borderWidth),
        );
      case 'arrow':
        return CustomPaint(
          painter: _ArrowPainter(s.fillColor, s.borderColor, s.borderWidth),
        );
      case 'star':
        return CustomPaint(
          painter: _StarPainter(s.fillColor, s.borderColor, s.borderWidth),
        );
      default:
        return Container(
          decoration: BoxDecoration(
            color: s.fillColor,
            border: Border.all(color: s.borderColor, width: s.borderWidth),
            borderRadius: BorderRadius.circular(s.borderRadius),
          ),
        );
    }
  }

  Widget _buildImageEl(SlideElement el) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFEAEAEA),
        border: Border.all(
          color: Colors.black54,
          width: 1,
          style: BorderStyle.solid,
        ),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.image_outlined, size: 32, color: Colors.black54),
          const SizedBox(height: 4),
          Text(
            'Image',
            style: GoogleFonts.spaceMono(
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // Returns 8 resize handle widgets positioned at corners and midpoints
  List<Widget> _buildResizeHandles(SlideElement el, Size canvasSize) {
    final accent = Theme.of(context).colorScheme.secondary;
    const hSize = 10.0;
    final w = el.size.width * canvasSize.width;
    final h = el.size.height * canvasSize.height;

    Widget handle(
      double relX,
      double relY,
      Offset Function(Offset delta) applyFn,
    ) {
      return Positioned(
        left: relX * w - hSize / 2,
        top: relY * h - hSize / 2,
        width: hSize,
        height: hSize,
        child: GestureDetector(
          onPanUpdate: (d) {
            _updateElement(el, (e) {
              final newPos = applyFn(d.delta);
              e.position = Offset(
                newPos.dx.clamp(0.0, 1.0),
                newPos.dy.clamp(0.0, 1.0),
              );
            });
          },
          child: Container(
            decoration: BoxDecoration(
              color: accent,
              border: Border.all(color: Colors.black, width: 1),
            ),
          ),
        ),
      );
    }

    return [
      // top-left: move pos + shrink size
      handle(0, 0, (d) {
        final dx = d.dx / canvasSize.width;
        final dy = d.dy / canvasSize.height;
        el.size = Size(
          (el.size.width - dx).clamp(0.1, 1.0),
          (el.size.height - dy).clamp(0.05, 1.0),
        );
        return Offset(el.position.dx + dx, el.position.dy + dy);
      }),
      // top-center
      handle(0.5, 0, (d) {
        final dy = d.dy / canvasSize.height;
        el.size = Size(el.size.width, (el.size.height - dy).clamp(0.05, 1.0));
        return Offset(el.position.dx, el.position.dy + dy);
      }),
      // top-right
      handle(1, 0, (d) {
        final dy = d.dy / canvasSize.height;
        el.size = Size(
          (el.size.width + d.dx / canvasSize.width).clamp(0.1, 1.0),
          (el.size.height - dy).clamp(0.05, 1.0),
        );
        return Offset(el.position.dx, el.position.dy + dy);
      }),
      // mid-right
      handle(1, 0.5, (d) {
        el.size = Size(
          (el.size.width + d.dx / canvasSize.width).clamp(0.1, 1.0),
          el.size.height,
        );
        return el.position;
      }),
      // bottom-right
      handle(1, 1, (d) {
        el.size = Size(
          (el.size.width + d.dx / canvasSize.width).clamp(0.1, 1.0),
          (el.size.height + d.dy / canvasSize.height).clamp(0.05, 1.0),
        );
        return el.position;
      }),
      // bottom-center
      handle(0.5, 1, (d) {
        el.size = Size(
          el.size.width,
          (el.size.height + d.dy / canvasSize.height).clamp(0.05, 1.0),
        );
        return el.position;
      }),
      // bottom-left
      handle(0, 1, (d) {
        final dx = d.dx / canvasSize.width;
        el.size = Size(
          (el.size.width - dx).clamp(0.1, 1.0),
          (el.size.height + d.dy / canvasSize.height).clamp(0.05, 1.0),
        );
        return Offset(el.position.dx + dx, el.position.dy);
      }),
      // mid-left
      handle(0, 0.5, (d) {
        final dx = d.dx / canvasSize.width;
        el.size = Size((el.size.width - dx).clamp(0.1, 1.0), el.size.height);
        return Offset(el.position.dx + dx, el.position.dy);
      }),
    ];
  }

  // Bottom thumbnail strip for narrow screens
  Widget _buildBottomThumbStrip(Color border) {
    final accent = Theme.of(context).colorScheme.secondary;
    return Container(
      height: 80,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(top: BorderSide(color: border, width: 2)),
      ),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(6),
        itemCount: _data.slides.length,
        itemBuilder: (_, i) {
          final isActive = i == _data.currentSlideIndex;
          return GestureDetector(
            onTap: () => _selectSlide(i),
            child: Container(
              width: 110,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                border: Border.all(
                  color: isActive ? accent : border,
                  width: isActive ? 2 : 1,
                ),
              ),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: _SlideThumbnail(slide: _data.slides[i]),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSpeakerNotes(Color border) {
    if (!_notesOpen) {
      return GestureDetector(
        onTap: () => setState(() => _notesOpen = true),
        child: Container(
          height: 32,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(top: BorderSide(color: border, width: 2)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Text(
                'SPEAKER NOTES',
                style: GoogleFonts.spaceMono(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
              const Spacer(),
              const Icon(Icons.expand_less, size: 16),
            ],
          ),
        ),
      );
    }
    final fg = Theme.of(context).colorScheme.onSurface;
    return Container(
      height: 100,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(top: BorderSide(color: border, width: 2)),
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: () => setState(() => _notesOpen = false),
            child: Container(
              height: 26,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: border, width: 1)),
              ),
              child: Row(
                children: [
                  Text(
                    'SPEAKER NOTES',
                    style: GoogleFonts.spaceMono(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                      color: fg,
                    ),
                  ),
                  const Spacer(),
                  Icon(Icons.expand_more, size: 16, color: fg),
                ],
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: _notesController,
              readOnly: _mode.isView,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              onChanged: (v) {
                _currentSlide.speakerNotes = v;
                _markSaving();
              },
              style: GoogleFonts.spaceMono(fontSize: 12, color: fg),
              decoration: const InputDecoration(
                border: InputBorder.none,
                hintText: 'Add notes for this slide...',
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlideThumbnail extends StatelessWidget {
  final Slide slide;
  const _SlideThumbnail({required this.slide});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          color: slide.backgroundColor,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              for (final el in slide.elements)
                Positioned(
                  left: el.position.dx * constraints.maxWidth,
                  top: el.position.dy * constraints.maxHeight,
                  width: el.size.width * constraints.maxWidth,
                  height: el.size.height * constraints.maxHeight,
                  child: _buildMini(el),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMini(SlideElement el) {
    switch (el.type) {
      case SlideElementType.text:
        return Padding(
          padding: const EdgeInsets.all(2),
          child: Text(
            el.style.text,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.spaceMono(
              fontSize: 5,
              fontWeight: el.style.bold ? FontWeight.bold : FontWeight.normal,
              color: el.style.textColor,
            ),
          ),
        );
      case SlideElementType.shape:
        return Container(
          decoration: BoxDecoration(
            color: el.style.fillColor,
            border: Border.all(color: el.style.borderColor, width: 0.5),
            shape: el.style.shapeType == 'circle'
                ? BoxShape.circle
                : BoxShape.rectangle,
          ),
        );
      case SlideElementType.image:
        return Container(
          color: const Color(0xFFD0D0D0),
          alignment: Alignment.center,
          child: const Icon(
            Icons.image_outlined,
            size: 10,
            color: Colors.black54,
          ),
        );
      case SlideElementType.table:
        return const SizedBox.shrink();
    }
  }
}

class _TrianglePainter extends CustomPainter {
  final Color fill;
  final Color border;
  final double borderWidth;
  _TrianglePainter(this.fill, this.border, this.borderWidth);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(0, size.height)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth,
    );
  }

  @override
  bool shouldRepaint(covariant _TrianglePainter old) =>
      old.fill != fill ||
      old.border != border ||
      old.borderWidth != borderWidth;
}

class _ArrowPainter extends CustomPainter {
  final Color fill;
  final Color border;
  final double borderWidth;
  _ArrowPainter(this.fill, this.border, this.borderWidth);

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final w = size.width;
    final path = Path()
      ..moveTo(0, h * 0.3)
      ..lineTo(w * 0.7, h * 0.3)
      ..lineTo(w * 0.7, h * 0.1)
      ..lineTo(w, h * 0.5)
      ..lineTo(w * 0.7, h * 0.9)
      ..lineTo(w * 0.7, h * 0.7)
      ..lineTo(0, h * 0.7)
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth,
    );
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter old) =>
      old.fill != fill ||
      old.border != border ||
      old.borderWidth != borderWidth;
}

class _StarPainter extends CustomPainter {
  final Color fill;
  final Color border;
  final double borderWidth;
  _StarPainter(this.fill, this.border, this.borderWidth);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final outer = (size.width < size.height ? size.width : size.height) / 2;
    final inner = outer * 0.4;
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final angle = (-90 + i * 36) * 3.1415926 / 180;
      final r = i.isEven ? outer : inner;
      final x = cx + r * (i.isEven ? _cos(angle) : _cos(angle));
      final y = cy + r * _sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth,
    );
  }

  static double _cos(double r) => 1 - (r * r) / 2 + (r * r * r * r) / 24;
  static double _sin(double r) =>
      r - (r * r * r) / 6 + (r * r * r * r * r) / 120;

  @override
  bool shouldRepaint(covariant _StarPainter old) =>
      old.fill != fill ||
      old.border != border ||
      old.borderWidth != borderWidth;
}

class _PresentMode extends StatefulWidget {
  final PresentationData data;
  const _PresentMode({required this.data});

  @override
  State<_PresentMode> createState() => _PresentModeState();
}

class _PresentModeState extends State<_PresentMode> {
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.data.currentSlideIndex;
  }

  void _next() {
    if (_index < widget.data.slides.length - 1) {
      setState(() => _index++);
    } else {
      Navigator.of(context).pop();
    }
  }

  void _prev() {
    if (_index > 0) setState(() => _index--);
  }

  @override
  Widget build(BuildContext context) {
    final slide = widget.data.slides[_index];
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final canvasSize = Size(
                    constraints.maxWidth,
                    constraints.maxHeight,
                  );
                  return Container(
                    color: slide.backgroundColor,
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        for (final el in slide.elements)
                          _PresentElement(element: el, canvasSize: canvasSize),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          Positioned.fill(
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _prev,
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _next,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 24,
            left: 16,
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                width: 36,
                height: 36,
                color: Colors.white,
                alignment: Alignment.center,
                child: const Icon(Icons.close, color: Colors.black),
              ),
            ),
          ),
          Positioned(
            top: 28,
            right: 20,
            child: Text(
              '${_index + 1} / ${widget.data.slides.length}',
              style: GoogleFonts.spaceMono(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PresentElement extends StatelessWidget {
  final SlideElement element;
  final Size canvasSize;
  const _PresentElement({required this.element, required this.canvasSize});

  @override
  Widget build(BuildContext context) {
    final left = element.position.dx * canvasSize.width;
    final top = element.position.dy * canvasSize.height;
    final w = element.size.width * canvasSize.width;
    final h = element.size.height * canvasSize.height;
    return Positioned(
      left: left,
      top: top,
      width: w,
      height: h,
      child: _buildContent(element),
    );
  }

  Widget _buildContent(SlideElement el) {
    switch (el.type) {
      case SlideElementType.text:
        return Padding(
          padding: const EdgeInsets.all(6),
          child: Align(
            alignment: el.style.textAlign == TextAlign.center
                ? Alignment.center
                : el.style.textAlign == TextAlign.right
                ? Alignment.centerRight
                : Alignment.centerLeft,
            child: Text(
              el.style.text,
              textAlign: el.style.textAlign,
              style: GoogleFonts.getFont(
                el.style.fontFamily,
                fontSize: el.style.fontSize,
                fontWeight: el.style.bold ? FontWeight.bold : FontWeight.normal,
                fontStyle: el.style.italic
                    ? FontStyle.italic
                    : FontStyle.normal,
                decoration: el.style.underline
                    ? TextDecoration.underline
                    : TextDecoration.none,
                color: el.style.textColor,
              ),
            ),
          ),
        );
      case SlideElementType.shape:
        if (el.style.shapeType == 'circle') {
          return Container(
            decoration: BoxDecoration(
              color: el.style.fillColor,
              shape: BoxShape.circle,
              border: Border.all(
                color: el.style.borderColor,
                width: el.style.borderWidth,
              ),
            ),
          );
        }
        return Container(
          decoration: BoxDecoration(
            color: el.style.fillColor,
            border: Border.all(
              color: el.style.borderColor,
              width: el.style.borderWidth,
            ),
            borderRadius: BorderRadius.circular(el.style.borderRadius),
          ),
        );
      case SlideElementType.image:
        return Container(
          color: const Color(0xFFEAEAEA),
          alignment: Alignment.center,
          child: const Icon(
            Icons.image_outlined,
            size: 48,
            color: Colors.black45,
          ),
        );
      case SlideElementType.table:
        return const SizedBox.shrink();
    }
  }
}
