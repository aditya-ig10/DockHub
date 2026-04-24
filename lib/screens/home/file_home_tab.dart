import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../config/constants.dart';
import '../../models/app_type.dart';
import '../../models/drive_file.dart';
import '../../providers/mock_data_provider.dart';
import '../../widgets/file_grid_card.dart';
import '../../widgets/file_list_tile.dart';

enum _ViewMode { list, grid }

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
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.78,
                ),
                delegate: SliverChildBuilderDelegate(
                  (_, i) =>
                      FileGridCard(file: recent[i], onTap: () => _open(recent[i])),
                  childCount: recent.length,
                ),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, i) =>
                    FileListTile(file: recent[i], onTap: () => _open(recent[i])),
                childCount: recent.length,
              ),
            ),
          if (starred.isNotEmpty) ...[
            const SliverToBoxAdapter(child: _SectionHeader(title: 'STARRED')),
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, i) =>
                    FileListTile(file: starred[i], onTap: () => _open(starred[i])),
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
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ],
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
            color: active ? Theme.of(context).colorScheme.secondary : Colors.transparent,
            border: Border.all(color: fg, width: 2),
          ),
          child: Icon(icon,
              size: 16, color: active ? Colors.black : fg),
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
        decoration: BoxDecoration(
          border: Border.all(color: border, width: 2),
        ),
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
