import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class NeoTag extends StatelessWidget {
  final String label;
  final Color color;
  final double fontSize;
  final EdgeInsets padding;

  const NeoTag({
    super.key,
    required this.label,
    required this.color,
    this.fontSize = 10,
    this.padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        border: Border.all(color: color, width: 1),
      ),
      child: Text(
        label.toUpperCase(),
        style: GoogleFonts.spaceMono(
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
          color: color,
          height: 1,
        ),
      ),
    );
  }
}
