import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_type.dart';
import '../models/drive_file.dart';
import '../services/drive_service.dart';
import 'auth_provider.dart';
import 'drive_link_provider.dart';
import 'docs_draft_provider.dart';
import 'sheets_provider.dart';
import 'slides_provider.dart';

final driveServiceProvider = Provider<DriveService>((_) => DriveService());
final driveListErrorProvider = StateProvider.family<String?, AppType>(
  (ref, type) => null,
);

/// Combines local-persisted files with Drive files (when signed in).
/// - Docs: local Quill JSON drafts (always) + Drive docs (when signed in)
/// - Sheets: local JSON sheets (always) + Drive sheets (when signed in)
/// - Slides: local JSON presentations (always) + Drive slides (when signed in)
final filesProvider = FutureProvider.family<List<DriveFile>, AppType>((
  ref,
  type,
) async {
  final driveLinks = ref.watch(driveLinkProvider);
  bool isLinkedToDrive(String localId) =>
      driveLinks.containsKey('${type.name}::$localId');

  // Build the local list for each type.
  List<DriveFile> localFiles;
  switch (type) {
    case AppType.docs:
      localFiles = ref
          .watch(docsDraftProvider)
          .values
          .map(
            (d) => DriveFile(
              id: d.fileId,
              name: d.title,
              type: AppType.docs,
              modifiedAt: d.updatedAt,
              isFromDrive: isLinkedToDrive(d.fileId),
            ),
          )
          .toList();
      break;
    case AppType.sheets:
      localFiles = ref
          .watch(sheetsProvider)
          .values
          .map(
            (s) => DriveFile(
              id: s.id,
              name: s.name,
              type: AppType.sheets,
              modifiedAt: DateTime.now(), // no modifiedAt on SheetData yet
              isFromDrive: isLinkedToDrive(s.id),
            ),
          )
          .toList();
      break;
    case AppType.slides:
      localFiles = ref
          .watch(slidesProvider)
          .values
          .map(
            (p) => DriveFile(
              id: p.id,
              name: p.name,
              type: AppType.slides,
              modifiedAt: DateTime.now(),
              isFromDrive: isLinkedToDrive(p.id),
            ),
          )
          .toList();
      break;
  }

  final user = ref.watch(authStateProvider).value;
  if (user == null) return localFiles;
  final isGoogleUser = user.providerData.any(
    (provider) => provider.providerId == 'google.com',
  );

  // Email-only users have no Google access token; show local files only.
  final googleToken = await ref
      .read(googleAuthServiceProvider)
      .getAccessToken();
  if (googleToken == null) {
    ref.read(driveListErrorProvider(type).notifier).state = isGoogleUser
        ? 'Drive authorization is missing. Reconnect Google to refresh Drive access.'
        : null;
    return localFiles;
  }

  try {
    final remote = await ref.read(driveServiceProvider).listFiles(type: type);
    ref.read(driveListErrorProvider(type).notifier).state = null;
    // Merge: remote wins for same ID, local shows files not on Drive yet.
    final merged = <String, DriveFile>{
      for (final f in localFiles) f.id: f,
      for (final f in remote) f.id: f,
    };
    final list = merged.values.toList()
      ..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return list;
  } on DriveException catch (e) {
    ref.read(driveListErrorProvider(type).notifier).state = e.message;
    // Drive is unreachable / token expired / quota — fall back to local files.
    return localFiles;
  } catch (e) {
    ref.read(driveListErrorProvider(type).notifier).state = e.toString();
    // Drive is unreachable / token expired / quota — fall back to local files.
    return localFiles;
  }
});

final docsFilesProvider = FutureProvider<List<DriveFile>>(
  (ref) => ref.watch(filesProvider(AppType.docs).future),
);

final sheetsFilesProvider = FutureProvider<List<DriveFile>>(
  (ref) => ref.watch(filesProvider(AppType.sheets).future),
);

final slidesFilesProvider = FutureProvider<List<DriveFile>>(
  (ref) => ref.watch(filesProvider(AppType.slides).future),
);

final searchQueryProvider = StateProvider<String>((_) => '');

final searchResultsProvider = FutureProvider<List<DriveFile>>((ref) async {
  final query = ref.watch(searchQueryProvider).trim();
  if (query.isEmpty) return const [];

  final lower = query.toLowerCase();
  final driveLinks = ref.watch(driveLinkProvider);
  bool isLinkedToDrive(AppType type, String localId) =>
      driveLinks.containsKey('${type.name}::$localId');

  // Always include matching local files.
  final localDocs = ref
      .read(docsDraftProvider)
      .values
      .where((d) => d.title.toLowerCase().contains(lower))
      .map(
        (d) => DriveFile(
          id: d.fileId,
          name: d.title,
          type: AppType.docs,
          modifiedAt: d.updatedAt,
          isFromDrive: isLinkedToDrive(AppType.docs, d.fileId),
        ),
      )
      .toList();
  final localSheets = ref
      .read(sheetsProvider)
      .values
      .where((s) => s.name.toLowerCase().contains(lower))
      .map(
        (s) => DriveFile(
          id: s.id,
          name: s.name,
          type: AppType.sheets,
          modifiedAt: DateTime.now(),
          isFromDrive: isLinkedToDrive(AppType.sheets, s.id),
        ),
      )
      .toList();
  final localSlides = ref
      .read(slidesProvider)
      .values
      .where((p) => p.name.toLowerCase().contains(lower))
      .map(
        (p) => DriveFile(
          id: p.id,
          name: p.name,
          type: AppType.slides,
          modifiedAt: DateTime.now(),
          isFromDrive: isLinkedToDrive(AppType.slides, p.id),
        ),
      )
      .toList();

  final localAll = [...localDocs, ...localSheets, ...localSlides];

  final user = ref.watch(authStateProvider).value;
  if (user == null) return localAll;

  final googleToken = await ref
      .read(googleAuthServiceProvider)
      .getAccessToken();
  if (googleToken == null) return localAll;

  try {
    final remote = await ref.read(driveServiceProvider).searchFiles(query);
    final merged = <String, DriveFile>{
      for (final f in localAll) f.id: f,
      for (final f in remote) f.id: f,
    };
    return merged.values.toList()
      ..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
  } catch (_) {
    return localAll;
  }
});
