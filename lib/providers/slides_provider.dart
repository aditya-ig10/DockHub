import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/slide_data.dart';

PresentationData _buildProductPitch() {
  final slides = <Slide>[
    // Slide 1: Title
    Slide(
      id: 'slide_1',
      layout: 'title',
      speakerNotes: 'Open with a strong tagline.',
      elements: [
        SlideElement(
          id: 'el_1_1',
          type: SlideElementType.text,
          position: const Offset(0.08, 0.32),
          size: const Size(0.84, 0.18),
          style: const SlideElementStyle(
            text: 'DOCKHUB',
            fontSize: 64,
            bold: true,
            textAlign: TextAlign.center,
            fontFamily: 'Bebas Neue',
            textColor: Colors.black,
          ),
        ),
        SlideElement(
          id: 'el_1_2',
          type: SlideElementType.text,
          position: const Offset(0.08, 0.55),
          size: const Size(0.84, 0.1),
          style: const SlideElementStyle(
            text: 'All your docs in one app',
            fontSize: 22,
            textAlign: TextAlign.center,
            textColor: Colors.black54,
          ),
        ),
      ],
    ),
    // Slide 2: Features
    Slide(
      id: 'slide_2',
      layout: 'titleContent',
      elements: [
        SlideElement(
          id: 'el_2_1',
          type: SlideElementType.text,
          position: const Offset(0.06, 0.08),
          size: const Size(0.88, 0.12),
          style: const SlideElementStyle(
            text: 'Features',
            fontSize: 40,
            bold: true,
            fontFamily: 'Bebas Neue',
          ),
        ),
        SlideElement(
          id: 'el_2_2',
          type: SlideElementType.text,
          position: const Offset(0.08, 0.28),
          size: const Size(0.84, 0.6),
          style: const SlideElementStyle(
            text:
                '• Brutalist design system\n• Docs, Sheets, Slides in one\n• Cloud sync ready\n• Offline-first drafts\n• Custom themes',
            fontSize: 20,
          ),
        ),
      ],
    ),
    // Slide 3: Comparison
    Slide(
      id: 'slide_3',
      layout: 'twoColumn',
      elements: [
        SlideElement(
          id: 'el_3_1',
          type: SlideElementType.text,
          position: const Offset(0.06, 0.08),
          size: const Size(0.88, 0.12),
          style: const SlideElementStyle(
            text: 'Why DockHub?',
            fontSize: 36,
            bold: true,
            fontFamily: 'Bebas Neue',
          ),
        ),
        SlideElement(
          id: 'el_3_2',
          type: SlideElementType.shape,
          position: const Offset(0.06, 0.26),
          size: const Size(0.4, 0.6),
          style: const SlideElementStyle(
            shapeType: 'rectangle',
            fillColor: Color(0xFFFFE500),
            borderColor: Colors.black,
            borderWidth: 2,
          ),
        ),
        SlideElement(
          id: 'el_3_3',
          type: SlideElementType.text,
          position: const Offset(0.08, 0.3),
          size: const Size(0.36, 0.5),
          style: const SlideElementStyle(
            text: 'Others\n\nFragmented\nGeneric design\nSlow loading',
            fontSize: 18,
            bold: true,
          ),
        ),
        SlideElement(
          id: 'el_3_4',
          type: SlideElementType.shape,
          position: const Offset(0.54, 0.26),
          size: const Size(0.4, 0.6),
          style: const SlideElementStyle(
            shapeType: 'rectangle',
            fillColor: Colors.black,
            borderColor: Colors.black,
            borderWidth: 2,
          ),
        ),
        SlideElement(
          id: 'el_3_5',
          type: SlideElementType.text,
          position: const Offset(0.56, 0.3),
          size: const Size(0.36, 0.5),
          style: const SlideElementStyle(
            text: 'DockHub\n\nUnified\nBrutalist style\nInstant',
            fontSize: 18,
            bold: true,
            textColor: Color(0xFFFFE500),
          ),
        ),
      ],
    ),
    // Slide 4: Image placeholder
    Slide(
      id: 'slide_4',
      layout: 'titleContent',
      elements: [
        SlideElement(
          id: 'el_4_1',
          type: SlideElementType.text,
          position: const Offset(0.06, 0.08),
          size: const Size(0.88, 0.12),
          style: const SlideElementStyle(
            text: 'Preview',
            fontSize: 36,
            bold: true,
            fontFamily: 'Bebas Neue',
          ),
        ),
        SlideElement(
          id: 'el_4_2',
          type: SlideElementType.image,
          position: const Offset(0.2, 0.25),
          size: const Size(0.6, 0.55),
          style: const SlideElementStyle(),
        ),
        SlideElement(
          id: 'el_4_3',
          type: SlideElementType.text,
          position: const Offset(0.2, 0.83),
          size: const Size(0.6, 0.08),
          style: const SlideElementStyle(
            text: 'Caption goes here',
            fontSize: 14,
            italic: true,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    ),
    // Slide 5: Thank You
    Slide(
      id: 'slide_5',
      layout: 'title',
      elements: [
        SlideElement(
          id: 'el_5_1',
          type: SlideElementType.text,
          position: const Offset(0.08, 0.4),
          size: const Size(0.84, 0.2),
          style: const SlideElementStyle(
            text: 'THANK YOU',
            fontSize: 72,
            bold: true,
            fontFamily: 'Bebas Neue',
            textAlign: TextAlign.center,
          ),
        ),
      ],
    ),
  ];

  return PresentationData(
    id: 'p_min_1',
    name: 'Product Pitch',
    slides: slides,
  );
}

PresentationData _buildBlankPresentation(String id, String name) {
  return PresentationData(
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
}

class SlidesNotifier extends StateNotifier<Map<String, PresentationData>> {
  SlidesNotifier()
      : super({
          'p_min_1': _buildProductPitch(),
        });

  PresentationData getOrCreate(String id, {String? name}) {
    final existing = state[id];
    if (existing != null) return existing;
    final created = _buildBlankPresentation(id, name ?? 'Untitled Presentation');
    state = {...state, id: created};
    return created;
  }

  void update(String id, PresentationData data) {
    state = {...state, id: data};
  }

  void rename(String id, String name) {
    final existing = state[id];
    if (existing == null) return;
    existing.name = name;
    state = {...state};
  }
}

final slidesProvider =
    StateNotifierProvider<SlidesNotifier, Map<String, PresentationData>>(
  (ref) => SlidesNotifier(),
);
