import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_type.dart';
import '../models/app_user.dart';
import '../models/drive_file.dart';
import 'docs_draft_provider.dart';
import 'sheets_provider.dart';
import 'slides_provider.dart';

// ---------------------------------------------------------------------------
// mockUserProvider — kept for compatibility; real user comes from authProvider
// ---------------------------------------------------------------------------
const mockUser = AppUser(name: 'Alex Doe', email: 'alex@dockhub.app');
final mockUserProvider = Provider<AppUser>((ref) => mockUser);

// ---------------------------------------------------------------------------
// mockFilesProvider — now sourced from real local persistence, not hardcoded.
// For Sheets and Slides we read the persisted notifier state, so data survives
// restarts and reflects actual edits the user made.
// ---------------------------------------------------------------------------
final mockFilesProvider = Provider.family<List<DriveFile>, AppType>((
  ref,
  type,
) {
  switch (type) {
    case AppType.docs:
      final drafts = ref.watch(docsDraftProvider);
      return drafts.values
          .map(
            (draft) => DriveFile(
              id: draft.fileId,
              name: draft.title,
              type: AppType.docs,
              modifiedAt: draft.updatedAt,
            ),
          )
          .toList()
        ..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));

    case AppType.sheets:
      final sheets = ref.watch(sheetsProvider);
      return sheets.values
          .map(
            (s) => DriveFile(
              id: s.id,
              name: s.name,
              type: AppType.sheets,
              modifiedAt: DateTime.now(),
            ),
          )
          .toList();

    case AppType.slides:
      final slides = ref.watch(slidesProvider);
      return slides.values
          .map(
            (p) => DriveFile(
              id: p.id,
              name: p.name,
              type: AppType.slides,
              modifiedAt: DateTime.now(),
            ),
          )
          .toList();
  }
});

final allMockFilesProvider = Provider<List<DriveFile>>((ref) {
  return [
    ...ref.watch(mockFilesProvider(AppType.docs)),
    ...ref.watch(mockFilesProvider(AppType.sheets)),
    ...ref.watch(mockFilesProvider(AppType.slides)),
  ];
});
