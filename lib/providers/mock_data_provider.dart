import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_type.dart';
import '../models/app_user.dart';
import '../models/drive_file.dart';
import 'docs_draft_provider.dart';

const mockUser = AppUser(name: 'Alex Doe', email: 'alex@dockhub.app');

final _minimalSheets = <DriveFile>[
  DriveFile(
    id: 's_min_1',
    name: 'Sheets Sample',
    type: AppType.sheets,
    modifiedAt: DateTime(2026, 4, 24, 9, 0),
    starred: true,
  ),
];

final _minimalSlides = <DriveFile>[
  DriveFile(
    id: 'p_min_1',
    name: 'Slides Sample',
    type: AppType.slides,
    modifiedAt: DateTime(2026, 4, 24, 9, 15),
    starred: true,
  ),
];

final mockUserProvider = Provider<AppUser>((ref) => mockUser);

final mockFilesProvider = Provider.family<List<DriveFile>, AppType>((
  ref,
  type,
) {
  switch (type) {
    case AppType.docs:
      final drafts = ref.watch(docsDraftProvider);
      final docs =
          drafts.values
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
      return docs;
    case AppType.sheets:
      return _minimalSheets;
    case AppType.slides:
      return _minimalSlides;
  }
});

final allMockFilesProvider = Provider<List<DriveFile>>((ref) {
  return [
    ...ref.watch(mockFilesProvider(AppType.docs)),
    ...ref.watch(mockFilesProvider(AppType.sheets)),
    ...ref.watch(mockFilesProvider(AppType.slides)),
  ];
});
