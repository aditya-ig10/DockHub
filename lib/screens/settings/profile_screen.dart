import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../config/constants.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/neo_button.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final name = user?.name ?? 'Guest';
    final email = user?.email ?? '';
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    final fg = Theme.of(context).colorScheme.onSurface;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final shadow = Theme.of(context).shadowColor;
    final accent = Theme.of(context).colorScheme.secondary;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            children: [
              Container(
                width: 128,
                height: 128,
                decoration: BoxDecoration(
                  color: accent,
                  border: Border.all(color: border, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: shadow,
                      offset: const Offset(6, 6),
                      blurRadius: 0,
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  initial,
                  style: GoogleFonts.bebasNeue(
                    fontSize: 72,
                    color: Colors.black,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                name.toUpperCase(),
                style: GoogleFonts.bebasNeue(
                  fontSize: 40,
                  letterSpacing: 2,
                  color: fg,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                email,
                style: GoogleFonts.spaceMono(
                  fontSize: 13,
                  color: fg.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  _Stat(label: 'DOCS', value: '12'),
                  const SizedBox(width: 10),
                  _Stat(label: 'SHEETS', value: '8'),
                  const SizedBox(width: 10),
                  _Stat(label: 'SLIDES', value: '5'),
                ],
              ),
              const SizedBox(height: 24),
              NeoButton(
                label: 'EDIT PROFILE',
                fullWidth: true,
                onPressed: () {},
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;

  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fg = Theme.of(context).colorScheme.onSurface;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border.all(color: border, width: 2),
          boxShadow: const [
            BoxShadow(
                color: Colors.black,
                offset: Offset(3, 3),
                blurRadius: 0),
          ],
        ),
        child: Column(
          children: [
            Text(
              value,
              style: GoogleFonts.bebasNeue(
                fontSize: 32,
                color: fg,
                height: 1,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.spaceMono(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
