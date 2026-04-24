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
}
