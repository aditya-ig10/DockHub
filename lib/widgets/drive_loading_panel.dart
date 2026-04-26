import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Brutalist loading card shown while we pull a Drive document into one of
/// the editors. Reused by Docs, Sheets, and Slides.
class DriveLoadingPanel extends StatelessWidget {
  final String label;
  const DriveLoadingPanel({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: fg, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Colors.black,
            offset: Offset(4, 4),
            blurRadius: 0,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: GoogleFonts.spaceMono(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.6,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// Thin horizontal strip used at the top of an editor when the document
/// originated from Google Drive.
class DriveSourceStrip extends StatelessWidget {
  final bool loading;
  final String idleLabel;
  final String loadingLabel;

  const DriveSourceStrip({
    super.key,
    required this.loading,
    this.idleLabel = 'SYNCED WITH GOOGLE DRIVE',
    this.loadingLabel = 'LOADING FROM GOOGLE DRIVE…',
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = Theme.of(context).colorScheme.secondary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A2233) : const Color(0xFFEDF3FF),
        border: Border(bottom: BorderSide(color: accent, width: 2)),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_done_outlined, size: 14),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              loading ? loadingLabel : idleLabel,
              style: GoogleFonts.spaceMono(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.4,
              ),
            ),
          ),
          if (loading)
            const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(strokeWidth: 1.5),
            ),
        ],
      ),
    );
  }
}
