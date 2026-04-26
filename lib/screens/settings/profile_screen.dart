import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../config/constants.dart';
import '../../models/app_type.dart';
import '../../models/drive_file.dart';
import '../../providers/auth_provider.dart';
import '../../providers/files_provider.dart';
import '../../widgets/neo_button.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _busy = false;

  Future<void> _connectGoogle() async {
    setState(() => _busy = true);
    try {
      final cred =
          await ref.read(googleAuthServiceProvider).signInWithGoogle();
      if (!mounted) return;
      if (cred != null) {
        // Refresh file lists so newly available Drive files appear.
        for (final t in AppType.values) {
          ref.invalidate(filesProvider(t));
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Google Drive connected ✓')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not connect Google: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final firebaseUser = ref.watch(authStateProvider).value;
    final isGoogleUser = firebaseUser?.providerData
            .any((p) => p.providerId == 'google.com') ??
        false;
    final isVerified = firebaseUser?.emailVerified ?? false;

    final docsAsync = ref.watch(filesProvider(AppType.docs));
    final sheetsAsync = ref.watch(filesProvider(AppType.sheets));
    final slidesAsync = ref.watch(filesProvider(AppType.slides));

    int countOf(AsyncValue<List<DriveFile>> v) => v.value?.length ?? 0;

    final docsCount = countOf(docsAsync);
    final sheetsCount = countOf(sheetsAsync);
    final slidesCount = countOf(slidesAsync);

    final name = user?.name ?? 'Guest';
    final email = user?.email ?? '';
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    final fg = Theme.of(context).colorScheme.onSurface;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final shadow = Theme.of(context).shadowColor;
    final accent = Theme.of(context).colorScheme.secondary;
    final photoUrl = user?.photoUrl;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'PROFILE',
          style: GoogleFonts.bebasNeue(
            fontSize: 22,
            letterSpacing: 3,
            color: fg,
          ),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: accent,
          onRefresh: () async {
            for (final t in AppType.values) {
              ref.invalidate(filesProvider(t));
            }
            await Future.wait([
              for (final t in AppType.values) ref.read(filesProvider(t).future),
            ]);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            children: [
              Center(
                child: Container(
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
                  child: photoUrl == null
                      ? Text(
                          initial,
                          style: GoogleFonts.bebasNeue(
                            fontSize: 72,
                            color: Colors.black,
                            height: 1,
                          ),
                        )
                      : ClipRect(
                          child: Image.network(
                            photoUrl,
                            width: 128,
                            height: 128,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Text(
                              initial,
                              style: GoogleFonts.bebasNeue(
                                fontSize: 72,
                                color: Colors.black,
                                height: 1,
                              ),
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 24),
              Center(
                child: Text(
                  name.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.bebasNeue(
                    fontSize: 40,
                    letterSpacing: 2,
                    color: fg,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Center(
                child: Text(
                  email,
                  style: GoogleFonts.spaceMono(
                    fontSize: 13,
                    color: fg.withValues(alpha: 0.7),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Badge(
                    label: isGoogleUser ? 'GOOGLE' : 'EMAIL',
                    color: isGoogleUser ? accent : Colors.blueAccent,
                  ),
                  _Badge(
                    label: isVerified ? 'VERIFIED' : 'UNVERIFIED',
                    color: isVerified ? Colors.green : Colors.redAccent,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  _Stat(
                    label: 'DOCS',
                    value: '$docsCount',
                    loading: docsAsync.isLoading,
                  ),
                  const SizedBox(width: 10),
                  _Stat(
                    label: 'SHEETS',
                    value: '$sheetsCount',
                    loading: sheetsAsync.isLoading,
                  ),
                  const SizedBox(width: 10),
                  _Stat(
                    label: 'SLIDES',
                    value: '$slidesCount',
                    loading: slidesAsync.isLoading,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (!isGoogleUser)
                _ConnectGoogleCard(
                  busy: _busy,
                  onConnect: _connectGoogle,
                ),
              if (!isGoogleUser) const SizedBox(height: 16),
              NeoButton(
                label: 'BACK TO SETTINGS',
                fullWidth: true,
                variant: NeoButtonVariant.secondary,
                onPressed: () => context.pop(),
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
  final bool loading;

  const _Stat({
    required this.label,
    required this.value,
    this.loading = false,
  });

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
              blurRadius: 0,
            ),
          ],
        ),
        child: Column(
          children: [
            loading
                ? SizedBox(
                    height: 32,
                    child: Center(
                      child: SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: fg,
                        ),
                      ),
                    ),
                  )
                : Text(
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

class _Badge extends StatelessWidget {
  final String label;
  final Color color;

  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Text(
        label,
        style: GoogleFonts.spaceMono(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.4,
          color: color,
        ),
      ),
    );
  }
}

class _ConnectGoogleCard extends StatelessWidget {
  final bool busy;
  final VoidCallback onConnect;

  const _ConnectGoogleCard({required this.busy, required this.onConnect});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fg = Theme.of(context).colorScheme.onSurface;
    final shadow = Theme.of(context).shadowColor;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: border, width: 2),
        boxShadow: [
          BoxShadow(
            color: shadow,
            offset: const Offset(4, 4),
            blurRadius: 0,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                color: const Color(0xFF4285F4),
                alignment: Alignment.center,
                child: Text(
                  'G',
                  style: GoogleFonts.bebasNeue(
                    fontSize: 24,
                    color: Colors.white,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'CONNECT GOOGLE DRIVE',
                  style: GoogleFonts.bebasNeue(
                    fontSize: 22,
                    letterSpacing: 1.5,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Sync your Docs, Sheets and Slides across devices, and back up local files to Drive.',
            style: GoogleFonts.spaceMono(
              fontSize: 12,
              color: fg.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 14),
          NeoButton(
            label: busy ? 'CONNECTING…' : 'CONNECT GOOGLE',
            fullWidth: true,
            variant: NeoButtonVariant.accent,
            onPressed: busy ? null : onConnect,
          ),
        ],
      ),
    );
  }
}
