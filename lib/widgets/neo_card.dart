import 'package:flutter/material.dart';

import '../config/constants.dart';

class NeoCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;
  final Color? background;
  final double borderWidth;
  final double shadowOffset;
  final Color? borderColor;
  final Color? shadowColor;

  const NeoCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.all(16),
    this.background,
    this.borderWidth = 2,
    this.shadowOffset = 4,
    this.borderColor,
    this.shadowColor,
  });

  @override
  State<NeoCard> createState() => _NeoCardState();
}

class _NeoCardState extends State<NeoCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border =
        widget.borderColor ??
        (isDark ? AppColors.darkBorder : AppColors.lightBorder);
    final shadow = widget.shadowColor ?? Theme.of(context).shadowColor;
    final bg = widget.background ?? Theme.of(context).colorScheme.surface;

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
        color: bg,
        border: Border.all(color: border, width: widget.borderWidth),
        boxShadow: [
          BoxShadow(
            color: shadow,
            offset: Offset(offset, offset),
            blurRadius: 0,
          ),
        ],
      ),
      padding: widget.padding,
      child: widget.child,
    );

    if (widget.onTap == null && widget.onLongPress == null) return content;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: content,
    );
  }
}
