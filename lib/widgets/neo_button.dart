import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../config/constants.dart';

enum NeoButtonVariant { primary, secondary, danger, accent }

class NeoButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final NeoButtonVariant variant;
  final IconData? icon;
  final Widget? leading;
  final bool fullWidth;
  final double shadowOffset;
  final EdgeInsetsGeometry padding;

  const NeoButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = NeoButtonVariant.primary,
    this.icon,
    this.leading,
    this.fullWidth = false,
    this.shadowOffset = 4,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
  });

  @override
  State<NeoButton> createState() => _NeoButtonState();
}

class _NeoButtonState extends State<NeoButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final shadow = Theme.of(context).shadowColor;
    final accent = Theme.of(context).colorScheme.secondary;

    Color bg;
    Color fg;
    Color borderColor = border;
    switch (widget.variant) {
      case NeoButtonVariant.primary:
        bg = isDark ? accent : Colors.black;
        fg = isDark ? Colors.black : accent;
        break;
      case NeoButtonVariant.secondary:
        bg = isDark ? AppColors.darkSurface : Colors.white;
        fg = isDark ? Colors.white : Colors.black;
        break;
      case NeoButtonVariant.danger:
        bg = isDark ? AppColors.darkSurface : Colors.white;
        fg = isDark ? AppColors.darkError : AppColors.lightError;
        borderColor = isDark ? AppColors.darkError : AppColors.lightError;
        break;
      case NeoButtonVariant.accent:
        bg = accent;
        fg = Colors.black;
        break;
    }

    final enabled = widget.onPressed != null;
    final offset = _pressed ? widget.shadowOffset / 2 : widget.shadowOffset;

    final content = AnimatedContainer(
      duration: const Duration(milliseconds: 80),
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(
        _pressed ? widget.shadowOffset / 2 : 0,
        _pressed ? widget.shadowOffset / 2 : 0,
        0,
      ),
      decoration: BoxDecoration(
        color: enabled ? bg : bg.withValues(alpha: 0.5),
        border: Border.all(color: borderColor, width: 2),
        boxShadow: [
          BoxShadow(
            color: shadow,
            offset: Offset(offset, offset),
            blurRadius: 0,
          ),
        ],
      ),
      padding: widget.padding,
      child: Row(
        mainAxisSize: widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (widget.leading != null) ...[
            widget.leading!,
            const SizedBox(width: 10),
          ] else if (widget.icon != null) ...[
            Icon(widget.icon, color: fg, size: 18),
            const SizedBox(width: 10),
          ],
          Text(
            widget.label,
            style: GoogleFonts.spaceMono(
              color: fg,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );

    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel:
          enabled ? () => setState(() => _pressed = false) : null,
      onTap: widget.onPressed,
      child: widget.fullWidth
          ? SizedBox(width: double.infinity, child: content)
          : content,
    );
  }
}
