import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../config/constants.dart';
import '../../models/app_type.dart';
import '../../models/drive_file.dart';
import '../../providers/docs_draft_provider.dart';
import '../../providers/files_provider.dart';
import '../../providers/home_ui_provider.dart';
import '../../providers/sheets_provider.dart';
import '../../providers/slides_provider.dart';
import '../../widgets/file_grid_card.dart';
import '../../widgets/file_list_tile.dart';
import '../../widgets/loading_brute.dart';
import '../../widgets/neo_context_menu.dart';

enum _ViewMode { list, grid }

enum _FileAction { open, edit, rename, toggleStar, delete }

class _FilePatch {
  final String? name;
  final bool? starred;
  final bool deleted;

  const _FilePatch({this.name, this.starred, this.deleted = false});

  _FilePatch copyWith({String? name, bool? starred, bool? deleted}) {
    return _FilePatch(
      name: name ?? this.name,
      starred: starred ?? this.starred,
      deleted: deleted ?? this.deleted,
    );
  }
}

class FileHomeTab extends ConsumerStatefulWidget {
  final AppType type;

  const FileHomeTab({super.key, required this.type});

  @override
  ConsumerState<FileHomeTab> createState() => _FileHomeTabState();
}

class _FileHomeTabState extends ConsumerState<FileHomeTab> {
  _ViewMode _mode = _ViewMode.grid;
  final Map<String, _FilePatch> _patches = {};

  Future<void> _refresh() async {
    ref.invalidate(filesProvider(widget.type));
    await ref.read(filesProvider(widget.type).future);
  }

  void _open(DriveFile file, {bool edit = false}) {
    final encodedName = Uri.encodeQueryComponent(file.name);
    final mode = edit ? 'edit' : 'view';
    context.push(
      '/editor/${file.type.name}/${file.id}?name=$encodedName&mode=$mode',
    );
  }

  DriveFile? _applyPatch(DriveFile file) {
    final patch = _patches[file.id];
    if (patch == null) return file;
    if (patch.deleted) return null;
    return file.copyWith(
      name: patch.name ?? file.name,
      starred: patch.starred ?? file.starred,
    );
  }

  Future<void> _showFileMenu(DriveFile file) async {
    final fabHidden = ref.read(homeFabHiddenProvider.notifier);
    fabHidden.state = true;
    _FileAction? action;
    try {
      action = await showNeoContextMenu<_FileAction>(
        context,
        title: file.name,
        items: [
          const NeoMenuItem(
            value: _FileAction.open,
            icon: Icons.visibility_outlined,
            label: 'OPEN',
          ),
          const NeoMenuItem(
            value: _FileAction.edit,
            icon: Icons.edit_outlined,
            label: 'EDIT',
          ),
          const NeoMenuItem(
            value: _FileAction.rename,
            icon: Icons.drive_file_rename_outline,
            label: 'RENAME',
          ),
          NeoMenuItem(
            value: _FileAction.toggleStar,
            icon: file.starred ? Icons.star : Icons.star_border,
            label: file.starred ? 'UNSTAR' : 'STAR',
          ),
          const NeoMenuItem(
            value: _FileAction.delete,
            icon: Icons.delete_outline,
            label: 'DELETE',
            destructive: true,
          ),
        ],
      );
    } finally {
      fabHidden.state = false;
    }

    if (action == null || !mounted) return;
    switch (action) {
      case _FileAction.open:
        _open(file);
        break;
      case _FileAction.edit:
        _open(file, edit: true);
        break;
      case _FileAction.rename:
        await _renameFile(file);
        break;
      case _FileAction.toggleStar:
        _toggleStar(file);
        break;
      case _FileAction.delete:
        await _deleteFile(file);
        break;
    }
  }

  void _toggleStar(DriveFile file) {
    final current = _patches[file.id];
    final nextStar = !(current?.starred ?? file.starred);
    setState(() {
      _patches[file.id] = (current ?? const _FilePatch()).copyWith(
        starred: nextStar,
      );
    });
    _showSnack(
      nextStar ? 'Starred "${file.name}".' : 'Unstarred "${file.name}".',
    );
  }

  Future<void> _renameFile(DriveFile file) async {
    final initial = _patches[file.id]?.name ?? file.name;
    final controller = TextEditingController(text: initial);
    final renamed = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
        final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
        return AlertDialog(
          title: const Text('Rename file'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'File name'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            Container(
              decoration: BoxDecoration(
                color: Theme.of(dialogContext).colorScheme.secondary,
                border: Border.all(color: border, width: 2),
              ),
              child: TextButton(
                onPressed: () =>
                    Navigator.of(dialogContext).pop(controller.text.trim()),
                child: const Text('Save'),
              ),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (!mounted || renamed == null || renamed.isEmpty) return;
    // Write rename to the real provider.
    switch (file.type) {
      case AppType.docs:
        await ref.read(docsDraftProvider.notifier).rename(file.id, renamed);
        break;
      case AppType.sheets:
        ref.read(sheetsProvider.notifier).rename(file.id, renamed);
        break;
      case AppType.slides:
        ref.read(slidesProvider.notifier).rename(file.id, renamed);
        break;
    }
    _showSnack('Renamed to "$renamed".');
  }

  Future<void> _deleteFile(DriveFile file) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete file?'),
        content: Text('"${file.name}" will be deleted from your device.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    switch (file.type) {
      case AppType.docs:
        await ref.read(docsDraftProvider.notifier).delete(file.id);
        break;
      case AppType.sheets:
        await ref.read(sheetsProvider.notifier).delete(file.id);
        break;
      case AppType.slides:
        await ref.read(slidesProvider.notifier).delete(file.id);
        break;
    }
    if (!mounted) return;
    _showSnack('"${file.name}" deleted.');
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final filesAsync = ref.watch(filesProvider(widget.type));
    final driveError = ref.watch(driveListErrorProvider(widget.type));

    return RefreshIndicator(
      onRefresh: _refresh,
      color: Theme.of(context).colorScheme.secondary,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: _SectionHeader(
              title: 'RECENT',
              trailing: _ViewToggle(
                mode: _mode,
                onChanged: (m) => setState(() => _mode = m),
              ),
            ),
          ),
          ...filesAsync.when(
            loading: () => [
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: LoadingBrute(label: 'LOADING…'),
                ),
              ),
            ],
            error: (e, _) => [
              SliverToBoxAdapter(
                child: _ErrorCard(
                  message: e.toString(),
                  onRetry: () => ref.invalidate(filesProvider(widget.type)),
                ),
              ),
            ],
            data: (files) {
              final patched = files
                  .map(_applyPatch)
                  .whereType<DriveFile>()
                  .toList();
              final driveOnly = patched.where((f) => f.isDriveItem).toList();
              final localOnly = patched.where((f) => !f.isDriveItem).toList();
              final recent = patched.take(6).toList();
              final starred = patched.where((f) => f.starred).toList();
              return [
                if (recent.isEmpty)
                  SliverToBoxAdapter(child: _EmptyState(type: widget.type))
                else if (_mode == _ViewMode.grid)
                  SliverPadding(
                    padding: const EdgeInsets.all(16),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 14,
                            childAspectRatio: 0.78,
                          ),
                      delegate: SliverChildBuilderDelegate(
                        (_, i) => FileGridCard(
                          file: recent[i],
                          onTap: () => _open(recent[i]),
                          onLongPress: () => _showFileMenu(recent[i]),
                          onMenu: () => _showFileMenu(recent[i]),
                        ),
                        childCount: recent.length,
                      ),
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => FileListTile(
                        file: recent[i],
                        onTap: () => _open(recent[i]),
                        onLongPress: () => _showFileMenu(recent[i]),
                        onMenu: () => _showFileMenu(recent[i]),
                      ),
                      childCount: recent.length,
                    ),
                  ),
                if (starred.isNotEmpty) ...[
                  const SliverToBoxAdapter(
                    child: _SectionHeader(title: 'STARRED'),
                  ),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => FileListTile(
                        file: starred[i],
                        onTap: () => _open(starred[i]),
                        onLongPress: () => _showFileMenu(starred[i]),
                        onMenu: () => _showFileMenu(starred[i]),
                      ),
                      childCount: starred.length,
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
                        onTap: () => _open(driveOnly[i]),
                        onLongPress: () => _showFileMenu(driveOnly[i]),
                        onMenu: () => _showFileMenu(driveOnly[i]),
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
                          driveError ??
                          'No Drive files found yet. Pull to refresh after connecting Google.',
                    ),
                  ),
                ],
                if (localOnly.isNotEmpty) ...[
                  const SliverToBoxAdapter(
                    child: _SectionHeader(title: 'ON THIS DEVICE'),
                  ),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => FileListTile(
                        file: localOnly[i],
                        onTap: () => _open(localOnly[i]),
                        onLongPress: () => _showFileMenu(localOnly[i]),
                        onMenu: () => _showFileMenu(localOnly[i]),
                      ),
                      childCount: localOnly.length,
                    ),
                  ),
                ],
              ];
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }
}

// The Drive banner is now in home_screen.dart

class _ErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorCard({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fg = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(border: Border.all(color: border, width: 2)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'COULDN\'T LOAD FILES',
              style: GoogleFonts.bebasNeue(
                fontSize: 26,
                letterSpacing: 2,
                color: fg,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              style: GoogleFonts.spaceMono(
                fontSize: 12,
                color: fg.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: onRetry,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondary,
                  border: Border.all(color: border, width: 2),
                ),
                child: Text(
                  'RETRY',
                  style: GoogleFonts.spaceMono(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                    color: Colors.black,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const _SectionHeader({required this.title, this.trailing});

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
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
        ],
      ),
    );
  }
}

class _ViewToggle extends StatelessWidget {
  final _ViewMode mode;
  final ValueChanged<_ViewMode> onChanged;

  const _ViewToggle({required this.mode, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    Widget btn(IconData icon, _ViewMode m) {
      final active = m == mode;
      return GestureDetector(
        onTap: () => onChanged(m),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: active
                ? Theme.of(context).colorScheme.secondary
                : Colors.transparent,
            border: Border.all(color: fg, width: 2),
          ),
          child: Icon(icon, size: 16, color: active ? Colors.black : fg),
        ),
      );
    }

    return Row(
      children: [
        btn(Icons.view_list, _ViewMode.list),
        const SizedBox(width: 6),
        btn(Icons.grid_view, _ViewMode.grid),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  final AppType type;
  const _EmptyState({required this.type});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fg = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(border: Border.all(color: border, width: 2)),
        child: Column(
          children: [
            Icon(type.icon, size: 40, color: fg),
            const SizedBox(height: 12),
            Text(
              'NO ${type.label} YET.',
              style: GoogleFonts.bebasNeue(
                fontSize: 28,
                letterSpacing: 2,
                color: fg,
              ),
            ),
          ],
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
      padding: const EdgeInsets.symmetric(horizontal: 16),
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
