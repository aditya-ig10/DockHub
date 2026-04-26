import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../config/constants.dart';

class _BottomNavItem {
  final String label;
  final IconData icon;

  const _BottomNavItem({required this.label, required this.icon});
}

const _bottomNavItems = <_BottomNavItem>[
  _BottomNavItem(label: 'RECENT', icon: Icons.access_time),
  _BottomNavItem(label: 'DOCS', icon: Icons.description_outlined),
  _BottomNavItem(label: 'SHEETS', icon: Icons.grid_on_outlined),
  _BottomNavItem(label: 'SLIDES', icon: Icons.slideshow_outlined),
];

class NeoBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const NeoBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final surface = Theme.of(context).colorScheme.surface;

    return Container(
      decoration: BoxDecoration(
        color: surface,
        border: Border(top: BorderSide(color: border, width: 2)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: List.generate(_bottomNavItems.length, (i) {
              final active = i == currentIndex;
              final item = _bottomNavItems[i];
              return Expanded(
                child: _NavItem(
                  label: item.label,
                  icon: item.icon,
                  active: active,
                  onTap: () => onTap(i),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _NavItem({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return InkWell(
      onTap: onTap,
      child: Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: active
                ? Theme.of(context).colorScheme.secondary
                : Colors.transparent,
            border: active ? Border.all(color: fg, width: 2) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: active ? Colors.black : fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.spaceMono(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                  color: active ? Colors.black : fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
