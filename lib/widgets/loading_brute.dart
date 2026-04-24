import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../config/constants.dart';

class LoadingBrute extends StatefulWidget {
  final String? label;

  const LoadingBrute({super.key, this.label});

  @override
  State<LoadingBrute> createState() => _LoadingBruteState();
}

class _LoadingBruteState extends State<LoadingBrute>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fg = Theme.of(context).colorScheme.onSurface;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(4, (i) {
                final phase = (_ctrl.value * 4 - i) % 4;
                final on = phase > 0 && phase < 1;
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: on
                        ? Theme.of(context).colorScheme.secondary
                        : Colors.transparent,
                    border: Border.all(color: border, width: 2),
                  ),
                );
              }),
            ),
          ),
          if (widget.label != null) ...[
            const SizedBox(height: 14),
            Text(
              widget.label!,
              style: GoogleFonts.spaceMono(
                color: fg,
                fontSize: 12,
                letterSpacing: 1.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
