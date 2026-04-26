import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../config/constants.dart';
import '../models/app_type.dart';
import '../models/drive_file.dart';
import 'neo_card.dart';
import 'neo_tag.dart';

class FileGridCard extends StatelessWidget {
  final DriveFile file;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onMenu;

  const FileGridCard({
    super.key,
    required this.file,
    this.onTap,
    this.onLongPress,
    this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fg = Theme.of(context).colorScheme.onSurface;

    return NeoCard(
      onTap: onTap,
      onLongPress: onLongPress,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: Container(
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                border: Border(bottom: BorderSide(color: border, width: 2)),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _DocLinesPainter(
                        color: fg.withValues(alpha: 0.15),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      width: 36,
                      height: 36,
                      color: file.type.accent,
                      alignment: Alignment.center,
                      child: Icon(
                        file.type.icon,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 2,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (file.starred)
                          Padding(
                            padding: const EdgeInsets.only(right: 2),
                            child: Icon(
                              Icons.star,
                              color: Theme.of(context).colorScheme.secondary,
                              size: 18,
                            ),
                          ),
                        IconButton(
                          icon: Icon(Icons.more_vert, size: 18, color: fg),
                          onPressed: onMenu,
                          splashRadius: 18,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.spaceMono(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    NeoTag(
                      label: _typeBadge(file.type),
                      color: file.type.accent,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _formatDate(file.modifiedAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.spaceMono(
                          fontSize: 10,
                          color: fg.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _typeBadge(AppType t) {
    switch (t) {
      case AppType.docs:
        return 'DOC';
      case AppType.sheets:
        return 'SHEET';
      case AppType.slides:
        return 'SLIDE';
    }
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inHours < 24) return 'TODAY';
    if (diff.inDays == 1) return 'YESTERDAY';
    if (diff.inDays < 7) return '${diff.inDays}D AGO';
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }
}

class _DocLinesPainter extends CustomPainter {
  final Color color;
  _DocLinesPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    const padding = 16.0;
    final start = size.height * 0.55;
    for (var y = start; y < size.height - 8; y += 10) {
      canvas.drawLine(
        Offset(padding, y),
        Offset(size.width - padding, y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DocLinesPainter oldDelegate) =>
      oldDelegate.color != color;
}
