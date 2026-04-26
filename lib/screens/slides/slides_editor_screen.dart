import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../config/constants.dart';
import '../../models/editor_mode.dart';
import '../../models/slide_data.dart';
import '../../providers/slides_provider.dart';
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
  late TextEditingController _titleController;
  late TextEditingController _notesController;
  bool _saving = false;
  bool _titleEditing = false;
  bool _notesOpen = true;

  @override
  void initState() {
    super.initState();
    _mode = widget.mode;
    _titleController = TextEditingController();
    _notesController = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final data = ref
          .read(slidesProvider.notifier)
          .getOrCreate(widget.fileId, name: widget.fileName);
      _titleController.text = data.name;
      _notesController.text = data.currentSlide.speakerNotes;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  PresentationData get _data =>
      ref.read(slidesProvider)[widget.fileId] ??
      ref.read(slidesProvider.notifier).getOrCreate(widget.fileId);

  Slide get _currentSlide => _data.currentSlide;

  SlideElement? get _selectedElement {
    if (_selectedElementId == null) return null;
    try {
      return _currentSlide.elements
          .firstWhere((e) => e.id == _selectedElementId);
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
    _data.slides.add(Slide(
      id: 'slide_${DateTime.now().millisecondsSinceEpoch}',
      backgroundColor: _data.theme.background,
      layout: 'blank',
    ));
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
          .map((e) => SlideElement(
                id: '${e.id}_copy${DateTime.now().millisecondsSinceEpoch}',
                type: e.type,
                position: e.position,
                size: e.size,
                rotation: e.rotation,
                style: e.style,
              ))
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
      _data.currentSlideIndex =
          (_data.currentSlideIndex - 1).clamp(0, _data.slides.length - 1);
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

  @override
  Widget build(BuildContext context) {
    ref.watch(slidesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final width = MediaQuery.sizeOf(context).width;
    final showThumbPanel = width >= 600;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(border),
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
            _buildSpeakerNotes(border),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(Color border) {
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
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            onPressed: _startPresent,
          ),
          const SizedBox(width: 6),
          if (_mode.isView)
            NeoButton(
              label: 'EDIT',
              variant: NeoButtonVariant.primary,
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              onPressed: _toggleMode,
            )
          else
            NeoButton(
              label: 'DONE',
              variant: NeoButtonVariant.primary,
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              onPressed: _toggleMode,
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
                onTap: _addTextElement),
            _shapeMenuBtn(),
            _toolBtn(
                icon: Icons.image_outlined,
                tooltip: 'Add image',
                onTap: _addImageElement),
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
              _divider(),
            ],
            if (selected != null && selected.type == SlideElementType.shape) ...[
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
                  e.style = e.style.copyWith(fillColor: c ?? Colors.transparent);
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
                  fontSize: 11, fontWeight: FontWeight.bold),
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
                right: 1, bottom: 1, child: Icon(Icons.arrow_drop_down, size: 14)),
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
                Text(t.name,
                    style: GoogleFonts.spaceMono(
                        fontSize: 11, fontWeight: FontWeight.bold)),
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
            Text(_data.theme.name.toUpperCase(),
                style: GoogleFonts.spaceMono(
                    fontSize: 10, fontWeight: FontWeight.bold)),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                onPressed: _addSlide,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSlideCanvas() {
    return GestureDetector(
      onTap: () => setState(() => _selectedElementId = null),
      child: Container(
        color: const Color(0xFFE0E0E0),
        padding: const EdgeInsets.all(16),
        child: Center(
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final canvasSize = Size(constraints.maxWidth, constraints.maxHeight);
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
    );
  }

  Widget _buildElement(SlideElement el, Size canvasSize) {
    final isSelected = _selectedElementId == el.id;
    final left = el.position.dx * canvasSize.width;
    final top = el.position.dy * canvasSize.height;
    final w = el.size.width * canvasSize.width;
    final h = el.size.height * canvasSize.height;

    Widget content;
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

    return Positioned(
      left: left,
      top: top,
      width: w,
      height: h,
      child: GestureDetector(
        onTap: () {
          if (_mode.isEdit) {
            setState(() => _selectedElementId = el.id);
          }
        },
        onDoubleTap: _mode.isEdit && el.type == SlideElementType.text
            ? () => _editTextElement(el)
            : null,
        onPanUpdate: _mode.isEdit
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
            border: isSelected
                ? Border.all(
                    color: Theme.of(context).colorScheme.secondary,
                    width: 2,
                  )
                : null,
          ),
          child: content,
        ),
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
        style: GoogleFonts.getFont(
          s.fontFamily == 'Bebas Neue' ? 'Bebas Neue' : 'Space Mono',
          fontSize: s.fontSize,
          fontWeight: s.bold ? FontWeight.bold : FontWeight.normal,
          fontStyle: s.italic ? FontStyle.italic : FontStyle.normal,
          decoration: s.underline ? TextDecoration.underline : TextDecoration.none,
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
        return CustomPaint(painter: _TrianglePainter(s.fillColor, s.borderColor, s.borderWidth));
      case 'arrow':
        return CustomPaint(painter: _ArrowPainter(s.fillColor, s.borderColor, s.borderWidth));
      case 'star':
        return CustomPaint(painter: _StarPainter(s.fillColor, s.borderColor, s.borderWidth));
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
          Text('Image',
              style: GoogleFonts.spaceMono(
                  fontSize: 11, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Future<void> _editTextElement(SlideElement el) async {
    final controller = TextEditingController(text: el.style.text);
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Edit text',
            style: GoogleFonts.spaceMono(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: null,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.of(context).pop(controller.text),
              child: const Text('Apply')),
        ],
      ),
    );
    if (result != null) {
      _updateElement(el, (e) {
        e.style = e.style.copyWith(text: result);
      });
    }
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
              Text('SPEAKER NOTES',
                  style: GoogleFonts.spaceMono(
                      fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1)),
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
                  Text('SPEAKER NOTES',
                      style: GoogleFonts.spaceMono(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                          color: fg)),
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
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
          child: const Icon(Icons.image_outlined, size: 10, color: Colors.black54),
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
      old.fill != fill || old.border != border || old.borderWidth != borderWidth;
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
      old.fill != fill || old.border != border || old.borderWidth != borderWidth;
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
  static double _sin(double r) => r - (r * r * r) / 6 + (r * r * r * r * r) / 120;

  @override
  bool shouldRepaint(covariant _StarPainter old) =>
      old.fill != fill || old.border != border || old.borderWidth != borderWidth;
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
                  final canvasSize = Size(constraints.maxWidth, constraints.maxHeight);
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
                el.style.fontFamily == 'Bebas Neue' ? 'Bebas Neue' : 'Space Mono',
                fontSize: el.style.fontSize,
                fontWeight: el.style.bold ? FontWeight.bold : FontWeight.normal,
                fontStyle: el.style.italic ? FontStyle.italic : FontStyle.normal,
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
                  color: el.style.borderColor, width: el.style.borderWidth),
            ),
          );
        }
        return Container(
          decoration: BoxDecoration(
            color: el.style.fillColor,
            border: Border.all(
                color: el.style.borderColor, width: el.style.borderWidth),
            borderRadius: BorderRadius.circular(el.style.borderRadius),
          ),
        );
      case SlideElementType.image:
        return Container(
          color: const Color(0xFFEAEAEA),
          alignment: Alignment.center,
          child: const Icon(Icons.image_outlined, size: 48, color: Colors.black45),
        );
      case SlideElementType.table:
        return const SizedBox.shrink();
    }
  }
}
