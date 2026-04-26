import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../config/constants.dart';
import '../../models/app_type.dart';
import '../../models/drive_file.dart';
import '../../providers/auth_provider.dart';
import '../../providers/files_provider.dart';
import '../../widgets/file_list_tile.dart';
import '../../widgets/loading_brute.dart';
import '../../widgets/neo_button.dart';
import '../../widgets/neo_context_menu.dart';

enum _RecentAction { open, edit, share, delete }

class RecentTab extends ConsumerWidget {
  const RecentTab({super.key});

  void _open(BuildContext context, DriveFile file, {bool edit = false}) {
    final encodedName = Uri.encodeQueryComponent(file.name);
    final mode = edit ? 'edit' : 'view';
    context.push(
      '/editor/${file.type.name}/${file.id}?name=$encodedName&mode=$mode',
    );
  }

  Future<void> _showMenu(BuildContext context, DriveFile file) async {
    final action = await showNeoContextMenu<_RecentAction>(
      context,
      title: file.name,
      items: const [
        NeoMenuItem(
          value: _RecentAction.open,
          icon: Icons.visibility_outlined,
          label: 'OPEN',
        ),
        NeoMenuItem(
          value: _RecentAction.edit,
          icon: Icons.edit_outlined,
          label: 'EDIT',
        ),
        NeoMenuItem(
          value: _RecentAction.share,
          icon: Icons.share_outlined,
          label: 'SHARE',
        ),
        NeoMenuItem(
          value: _RecentAction.delete,
          icon: Icons.delete_outline,
          label: 'DELETE',
          destructive: true,
        ),
      ],
    );
    if (action == null || !context.mounted) return;
    switch (action) {
      case _RecentAction.open:
        _open(context, file);
        break;
      case _RecentAction.edit:
        _open(context, file, edit: true);
        break;
      case _RecentAction.share:
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Share (mock)')));
        break;
      case _RecentAction.delete:
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Delete (mock)')));
        break;
    }
  }

  Future<void> _refresh(WidgetRef ref) async {
    for (final t in AppType.values) {
      ref.invalidate(filesProvider(t));
    }
    await Future.wait([
      for (final t in AppType.values) ref.read(filesProvider(t).future),
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docsAsync = ref.watch(filesProvider(AppType.docs));
    final sheetsAsync = ref.watch(filesProvider(AppType.sheets));
    final slidesAsync = ref.watch(filesProvider(AppType.slides));
    final driveErrors = [
      ref.watch(driveListErrorProvider(AppType.docs)),
      ref.watch(driveListErrorProvider(AppType.sheets)),
      ref.watch(driveListErrorProvider(AppType.slides)),
    ].whereType<String>().toList();
    final driveErrorMessage = driveErrors.isEmpty ? null : driveErrors.first;

    final loading =
        docsAsync.isLoading || sheetsAsync.isLoading || slidesAsync.isLoading;

    if (loading &&
        !docsAsync.hasValue &&
        !sheetsAsync.hasValue &&
        !slidesAsync.hasValue) {
      return const Center(child: LoadingBrute(label: 'LOADING…'));
    }

    final firebaseUser = ref.watch(authStateProvider).value;
    final isGoogleUser =
        firebaseUser?.providerData.any((p) => p.providerId == 'google.com') ??
        false;

    final all = <DriveFile>[
      ...?docsAsync.value,
      ...?sheetsAsync.value,
      ...?slidesAsync.value,
    ]..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));

    final today = <DriveFile>[];
    final earlier = <DriveFile>[];
    final driveOnly = <DriveFile>[];
    final now = DateTime.now();
    for (final file in all) {
      if (file.isDriveItem) driveOnly.add(file);
      if (now.difference(file.modifiedAt).inHours < 24) {
        today.add(file);
      } else {
        earlier.add(file);
      }
    }

    return RefreshIndicator(
      onRefresh: () => _refresh(ref),
      color: Theme.of(context).colorScheme.secondary,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (!isGoogleUser)
            SliverToBoxAdapter(
              child: _ConnectGoogleBanner(
                onConnect: () async {
                  try {
                    final cred = await ref
                        .read(googleAuthServiceProvider)
                        .signInWithGoogle();
                    if (cred != null) {
                      for (final t in AppType.values) {
                        ref.invalidate(filesProvider(t));
                      }
                    }
                  } catch (e) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Could not connect: $e')),
                    );
                  }
                },
              ),
            ),
          if (all.isEmpty)
            SliverFillRemaining(hasScrollBody: false, child: _EmptyRecent())
          else ...[
            if (today.isNotEmpty) ...[
              const SliverToBoxAdapter(child: _SectionHeader(title: 'TODAY')),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, i) => FileListTile(
                    file: today[i],
                    onTap: () => _open(context, today[i]),
                    onLongPress: () => _showMenu(context, today[i]),
                    onMenu: () => _showMenu(context, today[i]),
                  ),
                  childCount: today.length,
                ),
              ),
            ],
            if (earlier.isNotEmpty) ...[
              const SliverToBoxAdapter(child: _SectionHeader(title: 'EARLIER')),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, i) => FileListTile(
                    file: earlier[i],
                    onTap: () => _open(context, earlier[i]),
                    onLongPress: () => _showMenu(context, earlier[i]),
                    onMenu: () => _showMenu(context, earlier[i]),
                  ),
                  childCount: earlier.length,
                ),
              ),
            ],
            if (driveOnly.isNotEmpty) ...[
              const SliverToBoxAdapter(
                child: _SectionHeader(title: 'MY DRIVE'),
              ),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, i) => FileListTile(
                    file: driveOnly[i],
                    onTap: () => _open(context, driveOnly[i]),
                    onLongPress: () => _showMenu(context, driveOnly[i]),
                    onMenu: () => _showMenu(context, driveOnly[i]),
                  ),
                  childCount: driveOnly.length,
                ),
              ),
            ] else ...[
              const SliverToBoxAdapter(
                child: _SectionHeader(title: 'MY DRIVE'),
              ),
              SliverToBoxAdapter(
                child: _DrivePlaceholder(
                  message:
                      driveErrorMessage ??
                      'No Drive files found yet. Connect Google and pull to refresh.',
                ),
              ),
            ],
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Row(
        children: [
          Text(
            title,
            style: GoogleFonts.spaceMono(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
              color: fg,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Container(height: 2, color: fg)),
        ],
      ),
    );
  }
}

class _ConnectGoogleBanner extends StatelessWidget {
  final VoidCallback onConnect;
  const _ConnectGoogleBanner({required this.onConnect});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fg = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border.all(color: border, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  color: const Color(0xFF4285F4),
                  alignment: Alignment.center,
                  child: Text(
                    'G',
                    style: GoogleFonts.bebasNeue(
                      fontSize: 22,
                      color: Colors.white,
                      height: 1,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'CONNECT GOOGLE FOR DRIVE SYNC',
                    style: GoogleFonts.bebasNeue(
                      fontSize: 18,
                      letterSpacing: 1.5,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Pull your Docs, Sheets, Slides from Drive and back up local files.',
              style: GoogleFonts.spaceMono(
                fontSize: 11,
                color: fg.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(height: 10),
            NeoButton(
              label: 'CONNECT GOOGLE',
              fullWidth: true,
              variant: NeoButtonVariant.accent,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              onPressed: onConnect,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyRecent extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fg = Theme.of(context).colorScheme.onSurface;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            border: Border.all(color: border, width: 2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.access_time, size: 40, color: fg),
              const SizedBox(height: 12),
              Text(
                'NO RECENT FILES.',
                style: GoogleFonts.bebasNeue(
                  fontSize: 28,
                  letterSpacing: 2,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrivePlaceholder extends StatelessWidget {
  final String message;
  const _DrivePlaceholder({required this.message});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fg = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(border: Border.all(color: border, width: 2)),
        child: Text(
          message,
          style: GoogleFonts.spaceMono(
            fontSize: 11,
            color: fg.withValues(alpha: 0.78),
          ),
        ),
      ),
    );
  }
}
