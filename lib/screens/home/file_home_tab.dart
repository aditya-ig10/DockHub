import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../config/constants.dart';
import '../../models/app_type.dart';
import '../../models/drive_file.dart';
import '../../providers/docs_draft_provider.dart';
import '../../providers/home_ui_provider.dart';
import '../../providers/mock_data_provider.dart';
import '../../widgets/file_grid_card.dart';
import '../../widgets/file_list_tile.dart';

enum _ViewMode { list, grid }

enum _FileAction { open, share, exportPdf, delete }

class FileHomeTab extends ConsumerStatefulWidget {
  final AppType type;

  const FileHomeTab({super.key, required this.type});

  @override
  ConsumerState<FileHomeTab> createState() => _FileHomeTabState();
}

class _FileHomeTabState extends ConsumerState<FileHomeTab> {
  _ViewMode _mode = _ViewMode.grid;

  Future<void> _refresh() async {
    await Future.delayed(const Duration(milliseconds: 600));
  }

  void _open(DriveFile file) {
    if (widget.type == AppType.docs) {
      context.push('/editor/${widget.type.name}/${file.id}');
    } else {
      context.push('/coming-soon/${widget.type.name}');
    }
  }

  Future<void> _showFileMenu(DriveFile file) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final accent = Theme.of(context).colorScheme.secondary;
    final fg = Theme.of(context).colorScheme.onSurface;
    final fabHidden = ref.read(homeFabHiddenProvider.notifier);
    fabHidden.state = true;
    _FileAction? action;
    try {
      action = await showModalBottomSheet<_FileAction>(
        context: context,
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
        builder: (sheetContext) {
          final canDelete = file.type == AppType.docs;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(sheetContext).colorScheme.surface,
                  border: Border.all(color: border, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: accent,
                      offset: const Offset(6, 6),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 420),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: border, width: 2),
                            ),
                          ),
                          child: Text(
                            file.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.bebasNeue(
                              fontSize: 28,
                              letterSpacing: 2,
                              color: fg,
                            ),
                          ),
                        ),
                        _ActionTile(
                          icon: Icons.open_in_new,
                          label: 'OPEN',
                          onTap: () =>
                              Navigator.of(sheetContext).pop(_FileAction.open),
                        ),
                        _ActionTile(
                          icon: Icons.share,
                          label: 'SHARE',
                          onTap: () =>
                              Navigator.of(sheetContext).pop(_FileAction.share),
                        ),
                        _ActionTile(
                          icon: Icons.picture_as_pdf_outlined,
                          label: 'EXPORT PDF',
                          onTap: () => Navigator.of(
                            sheetContext,
                          ).pop(_FileAction.exportPdf),
                        ),
                        _ActionTile(
                          icon: Icons.delete_outline,
                          label: canDelete ? 'DELETE' : 'DELETE (DOCS ONLY)',
                          danger: true,
                          disabled: !canDelete,
                          onTap: () => Navigator.of(
                            sheetContext,
                          ).pop(_FileAction.delete),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    } finally {
      fabHidden.state = false;
    }

    if (action == null || !mounted) return;
    switch (action) {
      case _FileAction.open:
        _open(file);
        break;
      case _FileAction.share:
        await _shareFile(file);
        break;
      case _FileAction.exportPdf:
        await _exportPdf(file);
        break;
      case _FileAction.delete:
        await _deleteFile(file);
        break;
    }
  }

  Future<void> _shareFile(DriveFile file) async {
    if (file.type != AppType.docs) {
      _showSnack('Share currently supports Docs only.');
      return;
    }
    final notifier = ref.read(docsDraftProvider.notifier);
    final path = await notifier.documentPath(file.id);
    if (path == null) {
      _showSnack('Document file not found on device.');
      return;
    }
    await Clipboard.setData(ClipboardData(text: path));
    _showSnack('Document path copied to clipboard.');
  }

  Future<void> _deleteFile(DriveFile file) async {
    if (file.type != AppType.docs) {
      _showSnack('Only docs can be deleted right now.');
      return;
    }
    await ref.read(docsDraftProvider.notifier).delete(file.id);
    if (!mounted) return;
    _showSnack('Deleted "${file.name}".');
  }

  Future<void> _exportPdf(DriveFile file) async {
    if (file.type != AppType.docs) {
      _showSnack('Export currently supports Docs only.');
      return;
    }
    final path = await ref.read(docsDraftProvider.notifier).exportPdf(file.id);
    if (path == null) {
      _showSnack('Could not export PDF for this document.');
      return;
    }
    _showSnack('PDF exported to: $path');
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final files = ref.watch(mockFilesProvider(widget.type));
    final recent = files.take(6).toList();
    final starred = files.where((f) => f.starred).toList();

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
          if (recent.isEmpty)
            SliverToBoxAdapter(child: _EmptyState(type: widget.type))
          else if (_mode == _ViewMode.grid)
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.78,
                ),
                delegate: SliverChildBuilderDelegate(
                  (_, i) => FileGridCard(
                    file: recent[i],
                    onTap: () => _open(recent[i]),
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
                  onMenu: () => _showFileMenu(recent[i]),
                ),
                childCount: recent.length,
              ),
            ),
          if (starred.isNotEmpty) ...[
            const SliverToBoxAdapter(child: _SectionHeader(title: 'STARRED')),
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, i) => FileListTile(
                  file: starred[i],
                  onTap: () => _open(starred[i]),
                  onMenu: () => _showFileMenu(starred[i]),
                ),
                childCount: starred.length,
              ),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool disabled;
  final bool danger;

  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.disabled = false,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fg = Theme.of(context).colorScheme.onSurface;
    final color = disabled
        ? fg.withValues(alpha: 0.35)
        : (danger ? Theme.of(context).colorScheme.error : fg);
    return InkWell(
      onTap: disabled ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: border, width: 2)),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                border: Border.all(color: color, width: 2),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.spaceMono(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                  color: color,
                ),
              ),
            ),
            Icon(Icons.arrow_forward, size: 18, color: color),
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
