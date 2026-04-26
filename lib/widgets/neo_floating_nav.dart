import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class NavItem {
  final IconData icon;
  final String label;
  const NavItem({required this.icon, required this.label});
}

const homeNavItems = <NavItem>[
  NavItem(icon: Icons.access_time, label: 'RECENT'),
  NavItem(icon: Icons.description_outlined, label: 'DOCS'),
  NavItem(icon: Icons.grid_on_outlined, label: 'SHEETS'),
  NavItem(icon: Icons.slideshow_outlined, label: 'SLIDES'),
];

class NeoFloatingNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<NavItem> items;

  const NeoFloatingNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.items = homeNavItems,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? Colors.white : Colors.black;
    final border = isDark ? Colors.black : Colors.white;
    final accent = Theme.of(context).colorScheme.secondary;

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = constraints.maxWidth / items.length;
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
                  decoration: BoxDecoration(color: accent),
                ),
              ),
              Row(
                children: List.generate(items.length, (i) {
                  final active = i == currentIndex;
                  final fg = active
                      ? Colors.black
                      : (isDark ? Colors.black : Colors.white);
                  return Expanded(
                    child: InkWell(
                      onTap: () => onTap(i),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(items[i].icon, size: 16, color: fg),
                            const SizedBox(height: 2),
                            Text(
                              items[i].label,
                              style: GoogleFonts.spaceMono(
                                fontSize: 9,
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
