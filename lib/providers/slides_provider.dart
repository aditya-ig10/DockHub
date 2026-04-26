import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../models/slide_data.dart';

// ---------------------------------------------------------------------------
// Serialisation helpers
// ---------------------------------------------------------------------------

int _colorVal(Color c) => c.toARGB32();
Color _colorFrom(dynamic v) =>
    v == null ? Colors.black : Color(v as int);

Map<String, dynamic> _styleToMap(SlideElementStyle s) => {
      'text': s.text,
      'fontSize': s.fontSize,
      'bold': s.bold,
      'italic': s.italic,
      'underline': s.underline,
      'textColor': _colorVal(s.textColor),
      'textAlign': s.textAlign.name,
      'fontFamily': s.fontFamily,
      'fillColor': _colorVal(s.fillColor),
      'borderColor': _colorVal(s.borderColor),
      'borderWidth': s.borderWidth,
      'borderRadius': s.borderRadius,
      'opacity': s.opacity,
      'shapeType': s.shapeType,
    };

SlideElementStyle _styleFromMap(Map<String, dynamic> m) => SlideElementStyle(
      text: m['text'] as String? ?? '',
      fontSize: (m['fontSize'] as num?)?.toDouble() ?? 18,
      bold: m['bold'] as bool? ?? false,
      italic: m['italic'] as bool? ?? false,
      underline: m['underline'] as bool? ?? false,
      textColor: _colorFrom(m['textColor']),
      textAlign: TextAlign.values.firstWhere(
          (e) => e.name == (m['textAlign'] as String?),
          orElse: () => TextAlign.left),
      fontFamily: m['fontFamily'] as String? ?? 'Space Mono',
      fillColor: _colorFrom(m['fillColor']),
      borderColor: _colorFrom(m['borderColor']),
      borderWidth: (m['borderWidth'] as num?)?.toDouble() ?? 2,
      borderRadius: (m['borderRadius'] as num?)?.toDouble() ?? 0,
      opacity: (m['opacity'] as num?)?.toDouble() ?? 1.0,
      shapeType: m['shapeType'] as String? ?? 'rectangle',
    );

Map<String, dynamic> _elementToMap(SlideElement e) => {
      'id': e.id,
      'type': e.type.name,
      'posX': e.position.dx,
      'posY': e.position.dy,
      'sizeW': e.size.width,
      'sizeH': e.size.height,
      'rotation': e.rotation,
      'style': _styleToMap(e.style),
    };

SlideElement _elementFromMap(Map<String, dynamic> m) => SlideElement(
      id: m['id'] as String,
      type: SlideElementType.values.firstWhere(
          (e) => e.name == (m['type'] as String?),
          orElse: () => SlideElementType.text),
      position: Offset(
        (m['posX'] as num?)?.toDouble() ?? 0,
        (m['posY'] as num?)?.toDouble() ?? 0,
      ),
      size: Size(
        (m['sizeW'] as num?)?.toDouble() ?? 0.5,
        (m['sizeH'] as num?)?.toDouble() ?? 0.2,
      ),
      rotation: (m['rotation'] as num?)?.toDouble() ?? 0,
      style: _styleFromMap(m['style'] as Map<String, dynamic>? ?? {}),
    );

Map<String, dynamic> _slideToMap(Slide s) => {
      'id': s.id,
      'backgroundColor': _colorVal(s.backgroundColor),
      'speakerNotes': s.speakerNotes,
      'layout': s.layout,
      'elements': s.elements.map(_elementToMap).toList(),
    };

Slide _slideFromMap(Map<String, dynamic> m) => Slide(
      id: m['id'] as String,
      backgroundColor: _colorFrom(m['backgroundColor']),
      speakerNotes: m['speakerNotes'] as String? ?? '',
      layout: m['layout'] as String? ?? 'blank',
      elements: (m['elements'] as List<dynamic>? ?? [])
          .map((e) => _elementFromMap(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _presentationToMap(PresentationData p) => {
      'id': p.id,
      'name': p.name,
      'currentSlideIndex': p.currentSlideIndex,
      'themeName': p.theme.name,
      'slides': p.slides.map(_slideToMap).toList(),
    };

PresentationData _presentationFromMap(Map<String, dynamic> m) {
  final themeName = m['themeName'] as String? ?? 'Default';
  final theme = slideThemes.firstWhere(
    (t) => t.name == themeName,
    orElse: () => slideThemes.first,
  );
  return PresentationData(
    id: m['id'] as String,
    name: m['name'] as String? ?? 'Untitled Presentation',
    currentSlideIndex: m['currentSlideIndex'] as int? ?? 0,
    theme: theme,
    slides: (m['slides'] as List<dynamic>? ?? [])
        .map((s) => _slideFromMap(s as Map<String, dynamic>))
        .toList(),
  );
}



PresentationData _buildBlankPresentation(String id, String name) =>
    PresentationData(
      id: id,
      name: name,
      slides: [
        Slide(
          id: 'slide_${DateTime.now().millisecondsSinceEpoch}',
          layout: 'title',
          elements: [
            SlideElement(
              id: 'el_default',
              type: SlideElementType.text,
              position: const Offset(0.08, 0.4),
              size: const Size(0.84, 0.2),
              style: const SlideElementStyle(
                text: 'Click to edit title',
                fontSize: 48,
                bold: true,
                textAlign: TextAlign.center,
                fontFamily: 'Bebas Neue',
              ),
            ),
          ],
        ),
      ],
    );

// ---------------------------------------------------------------------------
// Notifier
// ---------------------------------------------------------------------------

class SlidesNotifier extends StateNotifier<Map<String, PresentationData>> {
  SlidesNotifier() : super(const {}) {
    _bootstrap();
  }

  // ── Disk helpers ──────────────────────────────────────────────────────────

  Future<Directory> _slidesDir() async {
    final base = Platform.isAndroid
        ? (await getExternalStorageDirectory() ??
            await getApplicationDocumentsDirectory())
        : await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/DockHub/Slides');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  String _safeId(String id) => id.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');

  Future<File> _fileFor(String id) async {
    final dir = await _slidesDir();
    return File('${dir.path}/${_safeId(id)}.json');
  }

  Future<void> _bootstrap() async {
    try {
      final dir = await _slidesDir();
      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList();

      final loaded = <String, PresentationData>{};
      for (final file in files) {
        try {
          final raw = await file.readAsString();
          final map = jsonDecode(raw) as Map<String, dynamic>;
          final pres = _presentationFromMap(map);
          loaded[pres.id] = pres;
        } catch (e) {
          debugPrint('Skip invalid slide file ${file.path}: $e');
        }
      }

      if (loaded.isNotEmpty) {
        state = {...state, ...loaded};
      }
    } catch (e) {
      debugPrint('SlidesNotifier._bootstrap error: $e');
    }
  }

  Future<void> _saveToDisk(String id, PresentationData data) async {
    try {
      final file = await _fileFor(id);
      await file.writeAsString(jsonEncode(_presentationToMap(data)));
    } catch (e) {
      debugPrint('SlidesNotifier._saveToDisk error: $e');
    }
  }

  // ── Public API ────────────────────────────────────────────────────────────

  /// Returns a unique name by appending "(2)", "(3)" … if needed.
  String uniqueName(String base) {
    final existingNames = state.values.map((p) => p.name).toSet();
    if (!existingNames.contains(base)) return base;
    var i = 2;
    while (existingNames.contains('$base ($i)')) {
      i++;
    }
    return '$base ($i)';
  }

  PresentationData getOrCreate(String id, {String? name}) {
    final existing = state[id];
    if (existing != null) return existing;
    final finalName = uniqueName(name ?? 'Untitled Presentation');
    final created = _buildBlankPresentation(id, finalName);
    state = {...state, id: created};
    _saveToDisk(id, created);
    return created;
  }

  void update(String id, PresentationData data) {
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
      debugPrint('SlidesNotifier.delete error: $e');
    }
  }
}

final slidesProvider =
    StateNotifierProvider<SlidesNotifier, Map<String, PresentationData>>(
  (ref) => SlidesNotifier(),
);
