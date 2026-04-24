import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_type.dart';
import '../models/app_user.dart';
import '../models/drive_file.dart';

const mockUser = AppUser(
  name: 'Alex Doe',
  email: 'alex@dockhub.app',
);

final _now = DateTime(2026, 4, 24, 10, 30);

final _mockDocs = <DriveFile>[
  DriveFile(
    id: 'd1',
    name: 'Q3 Report',
    type: AppType.docs,
    modifiedAt: _now.subtract(const Duration(hours: 2)),
    starred: true,
  ),
  DriveFile(
    id: 'd2',
    name: 'Meeting Notes',
    type: AppType.docs,
    modifiedAt: _now.subtract(const Duration(days: 1)),
  ),
  DriveFile(
    id: 'd3',
    name: 'Product Brief',
    type: AppType.docs,
    modifiedAt: _now.subtract(const Duration(days: 3)),
    starred: true,
  ),
  DriveFile(
    id: 'd4',
    name: 'Onboarding Playbook',
    type: AppType.docs,
    modifiedAt: _now.subtract(const Duration(days: 5)),
  ),
  DriveFile(
    id: 'd5',
    name: 'Hiring Loop',
    type: AppType.docs,
    modifiedAt: _now.subtract(const Duration(days: 10)),
  ),
  DriveFile(
    id: 'd6',
    name: 'Design Review',
    type: AppType.docs,
    modifiedAt: _now.subtract(const Duration(days: 14)),
  ),
];

final _mockSheets = <DriveFile>[
  DriveFile(
    id: 's1',
    name: 'Budget 2024',
    type: AppType.sheets,
    modifiedAt: _now.subtract(const Duration(hours: 4)),
    starred: true,
  ),
  DriveFile(
    id: 's2',
    name: 'Inventory Tracker',
    type: AppType.sheets,
    modifiedAt: _now.subtract(const Duration(days: 2)),
  ),
  DriveFile(
    id: 's3',
    name: 'Sales Pipeline',
    type: AppType.sheets,
    modifiedAt: _now.subtract(const Duration(days: 4)),
  ),
  DriveFile(
    id: 's4',
    name: 'OKRs 2026',
    type: AppType.sheets,
    modifiedAt: _now.subtract(const Duration(days: 6)),
    starred: true,
  ),
  DriveFile(
    id: 's5',
    name: 'Burn Rate',
    type: AppType.sheets,
    modifiedAt: _now.subtract(const Duration(days: 9)),
  ),
  DriveFile(
    id: 's6',
    name: 'Hiring Roster',
    type: AppType.sheets,
    modifiedAt: _now.subtract(const Duration(days: 12)),
  ),
];

final _mockSlides = <DriveFile>[
  DriveFile(
    id: 'p1',
    name: 'Product Pitch',
    type: AppType.slides,
    modifiedAt: _now.subtract(const Duration(hours: 6)),
    starred: true,
  ),
  DriveFile(
    id: 'p2',
    name: 'Team Update',
    type: AppType.slides,
    modifiedAt: _now.subtract(const Duration(days: 1, hours: 3)),
  ),
  DriveFile(
    id: 'p3',
    name: 'Investor Deck',
    type: AppType.slides,
    modifiedAt: _now.subtract(const Duration(days: 3)),
    starred: true,
  ),
  DriveFile(
    id: 'p4',
    name: 'Roadmap 2026',
    type: AppType.slides,
    modifiedAt: _now.subtract(const Duration(days: 5)),
  ),
  DriveFile(
    id: 'p5',
    name: 'All Hands',
    type: AppType.slides,
    modifiedAt: _now.subtract(const Duration(days: 8)),
  ),
  DriveFile(
    id: 'p6',
    name: 'Design Showcase',
    type: AppType.slides,
    modifiedAt: _now.subtract(const Duration(days: 13)),
  ),
];

final mockUserProvider = Provider<AppUser>((ref) => mockUser);

final mockFilesProvider =
    Provider.family<List<DriveFile>, AppType>((ref, type) {
  switch (type) {
    case AppType.docs:
      return _mockDocs;
    case AppType.sheets:
      return _mockSheets;
    case AppType.slides:
      return _mockSlides;
  }
});

final allMockFilesProvider = Provider<List<DriveFile>>((ref) {
  return [..._mockDocs, ..._mockSheets, ..._mockSlides];
});
