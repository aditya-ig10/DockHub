import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import '../models/app_type.dart';
import '../models/drive_file.dart';
import 'google_auth_service.dart';

class DriveService {
  Future<_AuthClient> _getAuthClient() async {
    final token = await GoogleAuthService.instance.getAccessToken();
    if (token == null) {
      throw const DriveException('Not signed in to Google.');
    }
    return _AuthClient({'Authorization': 'Bearer $token'});
  }

  String _mimeFor(AppType type) {
    switch (type) {
      case AppType.docs:
        return 'application/vnd.google-apps.document';
      case AppType.sheets:
        return 'application/vnd.google-apps.spreadsheet';
      case AppType.slides:
        return 'application/vnd.google-apps.presentation';
    }
  }

  AppType _typeFromMime(String? mime) {
    switch (mime) {
      case 'application/vnd.google-apps.spreadsheet':
        return AppType.sheets;
      case 'application/vnd.google-apps.presentation':
        return AppType.slides;
      default:
        return AppType.docs;
    }
  }

  Future<List<DriveFile>> listFiles({required AppType type}) async {
    final client = await _getAuthClient();
    try {
      final api = drive.DriveApi(client);
      final result = await api.files.list(
        q: "mimeType='${_mimeFor(type)}' and trashed=false",
        orderBy: 'modifiedTime desc',
        pageSize: 30,
        $fields: 'files(id,name,modifiedTime,thumbnailLink,starred)',
      );
      return (result.files ?? [])
          .map(
            (f) => DriveFile(
              id: f.id ?? '',
              name: f.name ?? 'Untitled',
              type: type,
              modifiedAt: f.modifiedTime ?? DateTime.now(),
              starred: f.starred ?? false,
            ),
          )
          .toList();
    } finally {
      client.close();
    }
  }

  Future<List<DriveFile>> searchFiles(String query) async {
    if (query.trim().isEmpty) return const [];
    final client = await _getAuthClient();
    try {
      final api = drive.DriveApi(client);
      final mimeQuery = [
        "mimeType='application/vnd.google-apps.document'",
        "mimeType='application/vnd.google-apps.spreadsheet'",
        "mimeType='application/vnd.google-apps.presentation'",
      ].join(' or ');
      final escaped = query.replaceAll("'", r"\'");
      final result = await api.files.list(
        q: "($mimeQuery) and name contains '$escaped' and trashed=false",
        orderBy: 'modifiedTime desc',
        pageSize: 20,
        $fields: 'files(id,name,modifiedTime,mimeType,thumbnailLink,starred)',
      );
      return (result.files ?? [])
          .map(
            (f) => DriveFile(
              id: f.id ?? '',
              name: f.name ?? 'Untitled',
              type: _typeFromMime(f.mimeType),
              modifiedAt: f.modifiedTime ?? DateTime.now(),
              starred: f.starred ?? false,
            ),
          )
          .toList();
    } finally {
      client.close();
    }
  }

  Future<DriveFile> createFile({
    required AppType type,
    required String name,
  }) async {
    final client = await _getAuthClient();
    try {
      final api = drive.DriveApi(client);
      final created = await api.files.create(
        drive.File()
          ..name = name
          ..mimeType = _mimeFor(type),
        $fields: 'id,name,modifiedTime',
      );
      return DriveFile(
        id: created.id ?? '',
        name: created.name ?? name,
        type: type,
        modifiedAt: created.modifiedTime ?? DateTime.now(),
        starred: false,
      );
    } finally {
      client.close();
    }
  }
}

class DriveException implements Exception {
  final String message;
  const DriveException(this.message);
  @override
  String toString() => message;
}

class _AuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _inner = http.Client();

  _AuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}
