import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/app_type.dart';

class NeoFloatingNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const NeoFloatingNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? Colors.white : Colors.black;
    final border = isDark ? Colors.black : Colors.white;
    final accent = Theme.of(context).colorScheme.secondary;

    const types = AppType.values;

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = constraints.maxWidth / types.length;
        return Container(
          decoration: BoxDecoration(
            color: bg,
            border: Border.all(color: border, width: 2),
            boxShadow: [
              BoxShadow(
                color: accent,
                offset: const Offset(6, 6),
                blurRadius: 0,
              ),
            ],
          ),
          height: 58,
          child: Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                left: itemWidth * currentIndex,
                top: 0,
                bottom: 0,
                width: itemWidth,
                child: Container(
                  margin: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: accent,
                  ),
                ),
              ),
              Row(
                children: List.generate(types.length, (i) {
                  final active = i == currentIndex;
                  final fg = active ? Colors.black : (isDark ? Colors.black : Colors.white);
                  return Expanded(
                    child: InkWell(
                      onTap: () => onTap(i),
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(types[i].icon, size: 16, color: fg),
                            const SizedBox(width: 6),
                            Text(
                              types[i].label,
                              style: GoogleFonts.spaceMono(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                                color: fg,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        );
      },
    );
  }
}
