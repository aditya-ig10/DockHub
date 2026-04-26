import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../config/constants.dart';

class NeoMenuItem<T> {
  final T value;
  final IconData icon;
  final String label;
  final bool destructive;
  final bool disabled;

  const NeoMenuItem({
    required this.value,
    required this.icon,
    required this.label,
    this.destructive = false,
    this.disabled = false,
  });
}

class NeoContextMenu<T> extends StatelessWidget {
  final String? title;
  final List<NeoMenuItem<T>> items;

  const NeoContextMenu({super.key, required this.items, this.title});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final accent = Theme.of(context).colorScheme.secondary;
    final fg = Theme.of(context).colorScheme.onSurface;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border.all(color: border, width: 2),
            boxShadow: [
              BoxShadow(
                color: accent,
                offset: const Offset(6, 6),
                blurRadius: 0,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (title != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: border, width: 2),
                    ),
                  ),
                  child: Text(
                    title!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.bebasNeue(
                      fontSize: 24,
                      letterSpacing: 2,
                      color: fg,
                    ),
                  ),
                ),
              for (final item in items)
                _MenuTile<T>(
                  item: item,
                  border: border,
                  fg: fg,
                  onTap: item.disabled
                      ? null
                      : () => Navigator.of(context).pop(item.value),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuTile<T> extends StatelessWidget {
  final NeoMenuItem<T> item;
  final Color border;
  final Color fg;
  final VoidCallback? onTap;

  const _MenuTile({
    required this.item,
    required this.border,
    required this.fg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = item.disabled
        ? fg.withValues(alpha: 0.35)
        : (item.destructive ? Theme.of(context).colorScheme.error : fg);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: border, width: 1)),
        ),
        child: Row(
          children: [
            Icon(item.icon, size: 18, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                item.label.toUpperCase(),
                style: GoogleFonts.spaceMono(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<T?> showNeoContextMenu<T>(
  BuildContext context, {
  String? title,
  required List<NeoMenuItem<T>> items,
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => NeoContextMenu<T>(title: title, items: items),
  );
}
