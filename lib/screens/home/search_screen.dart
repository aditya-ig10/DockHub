import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/app_type.dart';
import '../../models/drive_file.dart';
import '../../providers/files_provider.dart';
import '../../widgets/file_list_tile.dart';
import '../../widgets/loading_brute.dart';
import '../../widgets/neo_text_field.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _ctrl = TextEditingController();
  AppType? _filter;

  static const _recentSearches = [
    'BUDGET',
    'Q3 REPORT',
    'PITCH',
    'MEETING NOTES',
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _open(DriveFile file) {
    final encodedName = Uri.encodeQueryComponent(file.name);
    context.push(
      '/editor/${file.type.name}/${file.id}?name=$encodedName&mode=view',
    );
  }

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final query = ref.watch(searchQueryProvider);
    final resultsAsync = ref.watch(searchResultsProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: NeoTextField(
                      controller: _ctrl,
                      autofocus: true,
                      hint: 'SEARCH FILES…',
                      onChanged: (v) =>
                          ref.read(searchQueryProvider.notifier).state = v,
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: () => context.pop(),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        border: Border.all(color: fg, width: 2),
                      ),
                      child: Icon(Icons.close, color: fg),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _chip(
                    'ALL',
                    _filter == null,
                    () => setState(() => _filter = null),
                  ),
                  const SizedBox(width: 6),
                  for (final t in AppType.values) ...[
                    _chip(
                      t.label,
                      _filter == t,
                      () => setState(() => _filter = t),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (query.isEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'RECENT SEARCHES',
                    style: GoogleFonts.spaceMono(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                      color: fg.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              ),
              for (final r in _recentSearches)
                ListTile(
                  leading: const Icon(Icons.history, size: 18),
                  title: Text(
                    r,
                    style: GoogleFonts.spaceMono(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                      color: fg,
                    ),
                  ),
                  onTap: () {
                    _ctrl.text = r;
                    ref.read(searchQueryProvider.notifier).state = r;
                  },
                ),
            ] else
              Expanded(
                child: resultsAsync.when(
                  loading: () => const LoadingBrute(label: 'SEARCHING…'),
                  error: (e, _) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        e.toString(),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.spaceMono(
                          fontSize: 12,
                          color: fg.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  ),
                  data: (all) {
                    final filtered = _filter == null
                        ? all
                        : all.where((f) => f.type == _filter).toList();
                    if (filtered.isEmpty) {
                      return Center(
                        child: Text(
                          'NO RESULTS.',
                          style: GoogleFonts.bebasNeue(
                            fontSize: 32,
                            letterSpacing: 2,
                            color: fg,
                          ),
                        ),
                      );
                    }
                    return ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (_, i) => FileListTile(
                        file: filtered[i],
                        onTap: () => _open(filtered[i]),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, bool active, VoidCallback onTap) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? Theme.of(context).colorScheme.secondary
              : Colors.transparent,
          border: Border.all(color: fg, width: 2),
        ),
        child: Text(
          label,
          style: GoogleFonts.spaceMono(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1,
            color: active ? Colors.black : fg,
          ),
        ),
      ),
    );
  }
}
