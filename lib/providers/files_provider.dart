import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_type.dart';
import '../models/drive_file.dart';
import '../services/drive_service.dart';
import 'auth_provider.dart';
import 'docs_draft_provider.dart';

final driveServiceProvider = Provider<DriveService>((_) => DriveService());

/// Drive results for a given app type. Combines local drafts for [AppType.docs]
/// so users that haven't connected Google still see their local quill drafts.
final filesProvider =
    FutureProvider.family<List<DriveFile>, AppType>((ref, type) async {
  final localDocs = type == AppType.docs
      ? ref.watch(docsDraftProvider).values
            .map(
              (d) => DriveFile(
                id: d.fileId,
                name: d.title,
                type: AppType.docs,
                modifiedAt: d.updatedAt,
              ),
            )
            .toList()
      : const <DriveFile>[];

  final user = ref.watch(authStateProvider).value;
  if (user == null) return localDocs;

  // Email-only users have no Google access token; just show what we have locally.
  final googleToken =
      await ref.read(googleAuthServiceProvider).getAccessToken();
  if (googleToken == null) return localDocs;

  try {
    final remote = await ref.read(driveServiceProvider).listFiles(type: type);
    if (type != AppType.docs) return remote;
    final merged = <String, DriveFile>{
      for (final f in remote) f.id: f,
      for (final f in localDocs) f.id: f,
    };
    final list = merged.values.toList()
      ..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return list;
  } on DriveException {
    return localDocs;
  }
});

final docsFilesProvider =
    FutureProvider<List<DriveFile>>((ref) => ref.watch(filesProvider(AppType.docs).future));

final sheetsFilesProvider = FutureProvider<List<DriveFile>>(
    (ref) => ref.watch(filesProvider(AppType.sheets).future));

final slidesFilesProvider = FutureProvider<List<DriveFile>>(
    (ref) => ref.watch(filesProvider(AppType.slides).future));

final searchQueryProvider = StateProvider<String>((_) => '');

final searchResultsProvider = FutureProvider<List<DriveFile>>((ref) async {
  final query = ref.watch(searchQueryProvider).trim();
  if (query.isEmpty) return const [];

  final user = ref.watch(authStateProvider).value;
  if (user == null) return const [];

  final googleToken =
      await ref.read(googleAuthServiceProvider).getAccessToken();
  if (googleToken == null) {
    // Local-only fallback: search local docs by name.
    final lower = query.toLowerCase();
    return ref
        .read(docsDraftProvider)
        .values
        .where((d) => d.title.toLowerCase().contains(lower))
        .map(
          (d) => DriveFile(
            id: d.fileId,
            name: d.title,
            type: AppType.docs,
            modifiedAt: d.updatedAt,
          ),
        )
        .toList();
  }
  try {
    return await ref.read(driveServiceProvider).searchFiles(query);
  } on DriveException {
    return const [];
  }
});
