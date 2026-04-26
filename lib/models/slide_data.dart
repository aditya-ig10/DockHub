import 'package:flutter/material.dart';

enum SlideElementType { text, shape, image, table }

class SlideElementStyle {
  final String text;
  final double fontSize;
  final bool bold;
  final bool italic;
  final bool underline;
  final Color textColor;
  final TextAlign textAlign;
  final String fontFamily;
  final Color fillColor;
  final Color borderColor;
  final double borderWidth;
  final double borderRadius;
  final double opacity;
  final String shapeType; // 'rectangle', 'circle', 'triangle', 'arrow', 'star'

  const SlideElementStyle({
    this.text = '',
    this.fontSize = 18,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.textColor = Colors.black,
    this.textAlign = TextAlign.left,
    this.fontFamily = 'Space Mono',
    this.fillColor = const Color(0xFFFFE500),
    this.borderColor = Colors.black,
    this.borderWidth = 2,
    this.borderRadius = 0,
    this.opacity = 1.0,
    this.shapeType = 'rectangle',
  });

  SlideElementStyle copyWith({
    String? text,
    double? fontSize,
    bool? bold,
    bool? italic,
    bool? underline,
    Color? textColor,
    TextAlign? textAlign,
    String? fontFamily,
    Color? fillColor,
    Color? borderColor,
    double? borderWidth,
    double? borderRadius,
    double? opacity,
    String? shapeType,
  }) {
    return SlideElementStyle(
      text: text ?? this.text,
      fontSize: fontSize ?? this.fontSize,
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      underline: underline ?? this.underline,
      textColor: textColor ?? this.textColor,
      textAlign: textAlign ?? this.textAlign,
      fontFamily: fontFamily ?? this.fontFamily,
      fillColor: fillColor ?? this.fillColor,
      borderColor: borderColor ?? this.borderColor,
      borderWidth: borderWidth ?? this.borderWidth,
      borderRadius: borderRadius ?? this.borderRadius,
      opacity: opacity ?? this.opacity,
      shapeType: shapeType ?? this.shapeType,
    );
  }
}

class SlideElement {
  final String id;
  final SlideElementType type;
  Offset position; // 0..1 fractions
  Size size; // 0..1 fractions
  double rotation;
  SlideElementStyle style;

  SlideElement({
    required this.id,
    required this.type,
    required this.position,
    required this.size,
    this.rotation = 0,
    required this.style,
  });
}

class Slide {
  final String id;
  Color backgroundColor;
  List<SlideElement> elements;
  String speakerNotes;
  String layout; // 'blank', 'title', 'titleContent', 'twoColumn'

  Slide({
    required this.id,
    this.backgroundColor = Colors.white,
    List<SlideElement>? elements,
    this.speakerNotes = '',
    this.layout = 'blank',
  }) : elements = elements ?? [];
}

class SlideTheme {
  final String name;
  final Color background;
  final Color text;
  final Color accent;
  final String fontFamily;

  const SlideTheme({
    required this.name,
    required this.background,
    required this.text,
    required this.accent,
    this.fontFamily = 'Space Mono',
  });
}

const slideThemes = <SlideTheme>[
  SlideTheme(
    name: 'Default',
    background: Colors.white,
    text: Colors.black,
    accent: Color(0xFFFFE500),
  ),
  SlideTheme(
    name: 'Dark',
    background: Color(0xFF0A0A0A),
    text: Colors.white,
    accent: Color(0xFFFFE500),
  ),
  SlideTheme(
    name: 'Ocean',
    background: Color(0xFF003459),
    text: Colors.white,
    accent: Color(0xFF00A8E8),
  ),
  SlideTheme(
    name: 'Forest',
    background: Color(0xFF1B3B1F),
    text: Colors.white,
    accent: Color(0xFFB7E778),
  ),
  SlideTheme(
    name: 'Sunset',
    background: Color(0xFFFF6B35),
    text: Colors.white,
    accent: Color(0xFFFFD23F),
  ),
  SlideTheme(
    name: 'Corporate',
    background: Color(0xFF0B2545),
    text: Colors.white,
    accent: Color(0xFFD4AF37),
  ),
];

class PresentationData {
  final String id;
  String name;
  List<Slide> slides;
  int currentSlideIndex;
  SlideTheme theme;

  PresentationData({
    required this.id,
    required this.name,
    required this.slides,
    this.currentSlideIndex = 0,
    this.theme = const SlideTheme(
      name: 'Default',
      background: Colors.white,
      text: Colors.black,
      accent: Color(0xFFFFE500),
    ),
  });

  Slide get currentSlide => slides[currentSlideIndex];
}
