import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/constants.dart';
import '../../models/app_type.dart';
import '../../providers/auth_provider.dart';
import '../../providers/home_ui_provider.dart';
import '../../services/incoming_file_handler.dart';
import '../../widgets/neo_floating_nav.dart';

// Shell navigator key exposed so IncomingFileHandler can navigate.
final homeShellNavigatorKey = GlobalKey<NavigatorState>();

class HomeShell extends ConsumerStatefulWidget {
  final Widget child;
  final String location;

  const HomeShell({super.key, required this.child, required this.location});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  @override
  void initState() {
    super.initState();
    // Start listening for files shared from other apps.
    IncomingFileHandler.instance.init(ref, homeShellNavigatorKey);
  }

  @override
  void dispose() {
    IncomingFileHandler.instance.dispose();
    super.dispose();
  }

  String get location => widget.location;

  int get _currentIndex {
    if (location.startsWith('/home/docs')) return 1;
    if (location.startsWith('/home/sheets')) return 2;
    if (location.startsWith('/home/slides')) return 3;
    return 0;
  }

  void _onTap(BuildContext context, int idx) {
    switch (idx) {
      case 0:
        context.go('/home/recent');
        break;
      case 1:
        context.go('/home/docs');
        break;
      case 2:
        context.go('/home/sheets');
        break;
      case 3:
        context.go('/home/slides');
        break;
    }
  }

  void _onHorizontalDragEnd(BuildContext context, DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final idx = _currentIndex;
    if (velocity < -280 && idx < 3) {
      _onTap(context, idx + 1);
    } else if (velocity > 280 && idx > 0) {
      _onTap(context, idx - 1);
    }
  }

  void _showCreateSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: Border(top: BorderSide(color: border, width: 3)),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(width: 60, height: 4, color: border),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'CREATE NEW',
                  style: GoogleFonts.bebasNeue(
                    fontSize: 28,
                    letterSpacing: 2,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (final t in AppType.values)
              _CreateTile(
                type: t,
                onTap: () {
                  Navigator.of(ctx).pop();
                  final id =
                      '${t.name}_${DateTime.now().millisecondsSinceEpoch}';
                  final encodedName = Uri.encodeQueryComponent(
                    'Untitled ${t.singular}',
                  );
                  final templateQuery = t == AppType.docs
                      ? '&template=BLANK'
                      : '';
                  context.push(
                    '/editor/${t.name}/$id?mode=edit&name=$encodedName$templateQuery',
                  );
                },
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final shadow = Theme.of(context).shadowColor;
    final accent = Theme.of(context).colorScheme.secondary;
    final fg = Theme.of(context).colorScheme.onSurface;
    final idx = _currentIndex;
    final hideFab = ref.watch(homeFabHiddenProvider);
    final user = ref.watch(currentUserProvider);
    final initial = (user?.name.trim().isNotEmpty ?? false)
        ? user!.name.trim()[0].toUpperCase()
        : '?';

    return Scaffold(
      body: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              border: Border(bottom: BorderSide(color: border, width: 2)),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Text(
                      AppStrings.appName,
                      style: GoogleFonts.bebasNeue(
                        fontSize: 26,
                        letterSpacing: 4,
                        color: fg,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.search),
                      onPressed: () => context.push('/search'),
                    ),
                    GestureDetector(
                      onTap: () => context.push('/settings'),
                      child: Container(
                        width: 36,
                        height: 36,
                        margin: const EdgeInsets.only(left: 4),
                        decoration: BoxDecoration(
                          color: accent,
                          border: Border.all(color: border, width: 2),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          initial,
                          style: GoogleFonts.bebasNeue(
                            fontSize: 22,
                            color: Colors.black,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // ── Drive not configured banner ──────────────────────────────
          if (user == null) _DriveNotConfiguredBanner(),
          // ──────────────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
            child: FractionallySizedBox(
              widthFactor: 0.85,
              child: NeoFloatingNav(
                currentIndex: idx,
                onTap: (i) => _onTap(context, i),
              ),
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onHorizontalDragEnd: (details) =>
                        _onHorizontalDragEnd(context, details),
                    child: widget.child,
                  ),
                ),
                if (!hideFab)
                  Positioned(
                    right: 16,
                    bottom: 18,
                    child: GestureDetector(
                      onTap: () => _showCreateSheet(context),
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: accent,
                          border: Border.all(color: border, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: shadow,
                              offset: const Offset(4, 4),
                              blurRadius: 0,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.add,
                          size: 28,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Drive-not-configured banner
// ---------------------------------------------------------------------------
class _DriveNotConfiguredBanner extends ConsumerStatefulWidget {
  @override
  ConsumerState<_DriveNotConfiguredBanner> createState() =>
      _DriveNotConfiguredBannerState();
}

class _DriveNotConfiguredBannerState
    extends ConsumerState<_DriveNotConfiguredBanner> {
  bool _dismissed = false;
  bool _signing = false;

  Future<void> _connect() async {
    if (_signing) return;
    setState(() => _signing = true);
    try {
      await ref.read(googleAuthServiceProvider).signInWithGoogle();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Sign-in failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _signing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    // Use a vivid amber that works in both themes
    const bannerColor = Color(0xFFFFC107);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: bannerColor,
        border: Border.all(color: border, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            offset: const Offset(3, 3),
            blurRadius: 0,
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off, size: 20, color: Colors.black87),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'DRIVE NOT CONFIGURED',
                  style: GoogleFonts.spaceMono(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                    color: Colors.black,
                  ),
                ),
                Text(
                  'Files are saved locally. Connect to enable Drive sync.',
                  style: GoogleFonts.spaceMono(
                    fontSize: 9,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: _connect,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black,
                border: Border.all(color: border, width: 2),
              ),
              child: _signing
                  ? const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      'CONNECT',
                      style: GoogleFonts.spaceMono(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 4),
          InkWell(
            onTap: () => setState(() => _dismissed = true),
            child: const Icon(Icons.close, size: 18, color: Colors.black54),
          ),
        ],
      ),
    );
  }
}

class _CreateTile extends StatelessWidget {
  final AppType type;
  final VoidCallback onTap;

  const _CreateTile({required this.type, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fg = Theme.of(context).colorScheme.onSurface;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: border, width: 2)),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              color: type.accent,
              alignment: Alignment.center,
              child: Icon(type.icon, color: Colors.white),
            ),
            const SizedBox(width: 14),
            Text(
              'NEW ${type.singular}',
              style: GoogleFonts.spaceMono(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
                color: fg,
              ),
            ),
            const Spacer(),
            Icon(Icons.arrow_forward, color: fg),
          ],
        ),
      ),
    );
  }
}
