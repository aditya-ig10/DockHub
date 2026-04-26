import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../config/accent_colors.dart';
import '../../config/constants.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/neo_button.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final mode = ref.watch(themeModeProvider);
    final accent = ref.watch(accentProvider);
    final fg = Theme.of(context).colorScheme.onSurface;
    final accentColor = Theme.of(context).colorScheme.secondary;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SETTINGS',
                style: GoogleFonts.bebasNeue(
                  fontSize: 48,
                  letterSpacing: 3,
                  color: fg,
                ),
              ),
              const SizedBox(height: 20),
              _Group(
                title: 'APPEARANCE',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _subLabel(context, 'THEME'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _themeBtn(context, ref, 'LIGHT', ThemeMode.light, mode),
                        const SizedBox(width: 8),
                        _themeBtn(context, ref, 'DARK', ThemeMode.dark, mode),
                        const SizedBox(width: 8),
                        _themeBtn(
                          context,
                          ref,
                          'SYSTEM',
                          ThemeMode.system,
                          mode,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _subLabel(context, 'ACCENT COLOR'),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final opt in AccentOptions.all)
                          _AccentSwatch(
                            option: opt,
                            selected: opt.name == accent.name,
                            onTap: () =>
                                ref.read(accentProvider.notifier).set(opt),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _Group(
                title: 'ACCOUNT',
                child: Column(
                  children: [
                    InkWell(
                      onTap: () => context.push('/settings/profile'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: accentColor,
                                border: Border.all(color: fg, width: 2),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                _initial(user?.name),
                                style: GoogleFonts.bebasNeue(
                                  fontSize: 24,
                                  color: Colors.black,
                                  height: 1,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user?.name ?? 'Guest',
                                    style: GoogleFonts.spaceMono(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: fg,
                                    ),
                                  ),
                                  Text(
                                    user?.email ?? '',
                                    style: GoogleFonts.spaceMono(
                                      fontSize: 12,
                                      color: fg.withValues(alpha: 0.7),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.arrow_forward, color: fg),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    NeoButton(
                      label: 'MANAGE ACCOUNT',
                      fullWidth: true,
                      variant: NeoButtonVariant.secondary,
                      onPressed: () => context.push('/settings/profile'),
                    ),
                    const SizedBox(height: 10),
                    NeoButton(
                      label: 'SIGN OUT',
                      fullWidth: true,
                      variant: NeoButtonVariant.danger,
                      onPressed: () async {
                        await ref
                            .read(googleAuthServiceProvider)
                            .signOut();
                        if (!context.mounted) return;
                        context.go('/login');
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _Group(
                title: 'APP',
                child: Column(
                  children: [
                    _tile(context, 'VERSION', 'v${AppStrings.version}'),
                    _tile(
                      context,
                      'ABOUT DOCKHUB',
                      '',
                      onTap: () => context.push('/settings/about'),
                    ),
                    _tile(context, 'SEND FEEDBACK', '', onTap: () {}),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _initial(String? name) {
    final trimmed = name?.trim() ?? '';
    return trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
  }

  Widget _subLabel(BuildContext context, String label) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Text(
      label,
      style: GoogleFonts.spaceMono(
        fontSize: 11,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.5,
        color: fg.withValues(alpha: 0.6),
      ),
    );
  }

  Widget _themeBtn(
    BuildContext context,
    WidgetRef ref,
    String label,
    ThemeMode mode,
    ThemeMode current,
  ) {
    final active = mode == current;
    final fg = Theme.of(context).colorScheme.onSurface;
    final accent = Theme.of(context).colorScheme.secondary;
    return Expanded(
      child: GestureDetector(
        onTap: () => ref.read(themeModeProvider.notifier).set(mode),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? accent : Colors.transparent,
            border: Border.all(color: fg, width: 2),
          ),
          child: Text(
            label,
            style: GoogleFonts.spaceMono(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
              color: active ? Colors.black : fg,
            ),
          ),
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    String title,
    String trailing, {
    VoidCallback? onTap,
  }) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.spaceMono(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                  color: fg,
                ),
              ),
            ),
            if (trailing.isNotEmpty)
              Text(
                trailing,
                style: GoogleFonts.spaceMono(
                  fontSize: 12,
                  color: fg.withValues(alpha: 0.7),
                ),
              )
            else
              Icon(Icons.arrow_forward, size: 18, color: fg),
          ],
        ),
      ),
    );
  }
}

class _AccentSwatch extends StatelessWidget {
  final AccentOption option;
  final bool selected;
  final VoidCallback onTap;

  const _AccentSwatch({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? Colors.white : Colors.black;
    final color = option.colorFor(Theme.of(context).brightness);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: border, width: selected ? 3 : 2),
        ),
        child: selected
            ? const Icon(Icons.check, color: Colors.black, size: 20)
            : null,
      ),
    );
  }
}

class _Group extends StatelessWidget {
  final String title;
  final Widget child;

  const _Group({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final shadow = Theme.of(context).shadowColor;
    final accent = Theme.of(context).colorScheme.secondary;
    final fg = Theme.of(context).colorScheme.onSurface;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: border, width: 2),
        boxShadow: [
          BoxShadow(color: shadow, offset: const Offset(4, 4), blurRadius: 0),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: accent,
              border: Border(bottom: BorderSide(color: border, width: 2)),
            ),
            child: Text(
              title,
              style: GoogleFonts.bebasNeue(
                fontSize: 20,
                letterSpacing: 2,
                color: Colors.black,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: DefaultTextStyle(
              style: GoogleFonts.spaceMono(color: fg),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}
