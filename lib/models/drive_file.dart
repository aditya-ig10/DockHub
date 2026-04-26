import 'app_type.dart';

class DriveFile {
  static final RegExp _driveIdPattern = RegExp(r'^[a-zA-Z0-9_\-]{25,}$');

  final String id;
  final String name;
  final AppType type;
  final DateTime modifiedAt;
  final bool starred;
  final String? owner;
  final bool isFromDrive;
  final String? mimeType;

  const DriveFile({
    required this.id,
    required this.name,
    required this.type,
    required this.modifiedAt,
    this.starred = false,
    this.owner,
    this.isFromDrive = false,
    this.mimeType,
  });

  bool get isDriveItem => isFromDrive || _driveIdPattern.hasMatch(id);

  /// Returns true when this file maps cleanly to one of the editors (Doc /
  /// Sheet / Slide). PDFs, images, and arbitrary uploads should go through
  /// the preview surface instead.
  bool get isEditableInEditor {
    if (mimeType == null) return true; // unknown → assume native editor
    const supported = {
      'application/vnd.google-apps.document',
      'application/vnd.google-apps.spreadsheet',
      'application/vnd.google-apps.presentation',
    };
    return supported.contains(mimeType);
  }

  DriveFile copyWith({
    String? id,
    String? name,
    AppType? type,
    DateTime? modifiedAt,
    bool? starred,
    String? owner,
    bool? isFromDrive,
    String? mimeType,
  }) {
    return DriveFile(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      starred: starred ?? this.starred,
      owner: owner ?? this.owner,
      isFromDrive: isFromDrive ?? this.isFromDrive,
      mimeType: mimeType ?? this.mimeType,
    );
  }
}
