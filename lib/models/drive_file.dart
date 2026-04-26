import 'app_type.dart';

class DriveFile {
  final String id;
  final String name;
  final AppType type;
  final DateTime modifiedAt;
  final bool starred;
  final String? owner;

  const DriveFile({
    required this.id,
    required this.name,
    required this.type,
    required this.modifiedAt,
    this.starred = false,
    this.owner,
  });

  DriveFile copyWith({
    String? id,
    String? name,
    AppType? type,
    DateTime? modifiedAt,
    bool? starred,
    String? owner,
  }) {
    return DriveFile(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      starred: starred ?? this.starred,
      owner: owner ?? this.owner,
    );
  }
}
