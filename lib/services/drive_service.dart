import 'dart:async';
import 'dart:convert';

import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import '../models/app_type.dart';
import '../models/drive_file.dart';
import 'google_auth_service.dart';

class DriveService {
  static const _driveFields =
      'id,name,modifiedTime,thumbnailLink,starred,mimeType';

  Future<_AuthClient> _getAuthClient({bool forceRefresh = false}) async {
    final token = await GoogleAuthService.instance.getAccessToken(
      forceRefresh: forceRefresh,
    );
    if (token == null) {
      throw const DriveException('Not signed in to Google.');
    }
    return _AuthClient({'Authorization': 'Bearer $token'});
  }

  /// Runs a Drive API call. If it fails with a 401, clears the cached token,
  /// silently refreshes, and retries once. Any other error is wrapped in
  /// [DriveException] so callers don't have to know about googleapis internals.
  Future<T> _withRetry<T>(Future<T> Function(_AuthClient client) op) async {
    var client = await _getAuthClient();
    try {
      return await op(client);
    } catch (e) {
      final failure = _toException(e);
      if (!failure.needsReconnect) throw failure;
      // Refresh and retry exactly once.
      client.close();
      await GoogleAuthService.instance.clearCachedToken();
      try {
        client = await _getAuthClient(forceRefresh: true);
      } on DriveException {
        rethrow;
      } catch (_) {
        throw const DriveException('Drive sign-in expired. Please reconnect.');
      }
      try {
        return await op(client);
      } catch (e2) {
        throw _toException(e2);
      }
    } finally {
      client.close();
    }
  }

  DriveException _toException(Object e) {
    if (e is! drive.DetailedApiRequestError) {
      return DriveException(e.toString(), code: DriveErrorCode.unknown);
    }

    final message = (e.message ?? '').toLowerCase();
    final reasons = _reasons(e);
    bool hasReason(String value) => reasons.contains(value.toLowerCase());

    if (e.status == 401 ||
        hasReason('authError') ||
        message.contains('insufficient authentication scopes') ||
        message.contains('invalid credentials')) {
      return const DriveException(
        'Drive access expired. Reconnect Google to refresh.',
        code: DriveErrorCode.authExpired,
      );
    }

    if (hasReason('accessNotConfigured') ||
        hasReason('serviceDisabled') ||
        message.contains('has not been used in project') ||
        message.contains('api is disabled')) {
      return const DriveException(
        'Google Drive API is not enabled for this app project. Enable Drive API in Google Cloud Console, then reconnect.',
        code: DriveErrorCode.apiDisabled,
      );
    }

    if (hasReason('dailyLimitExceeded') ||
        hasReason('rateLimitExceeded') ||
        hasReason('userRateLimitExceeded') ||
        hasReason('quotaExceeded')) {
      return const DriveException(
        'Google Drive quota/rate limit reached. Try again in a few minutes.',
        code: DriveErrorCode.quotaExceeded,
      );
    }

    if (e.status == 403 ||
        hasReason('insufficientPermissions') ||
        hasReason('insufficientFilePermissions')) {
      return DriveException(
        e.message ??
            'Drive permission denied. Reconnect with full Drive permissions.',
        code: DriveErrorCode.permissionDenied,
      );
    }

    if (e.status == 404 || hasReason('notFound')) {
      return const DriveException(
        'Drive file not found.',
        code: DriveErrorCode.notFound,
      );
    }

    return DriveException(
      e.message ?? 'Drive request failed (${e.status}).',
      code: DriveErrorCode.unknown,
    );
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

  Set<String> _reasons(drive.DetailedApiRequestError error) {
    final out = <String>{};
    for (final detail in error.errors) {
      final reason = detail.reason?.trim();
      if (reason != null && reason.isNotEmpty) {
        out.add(reason.toLowerCase());
      }
    }
    final fromJson = error.jsonResponse?['error'];
    if (fromJson is Map) {
      final errors = fromJson['errors'];
      if (errors is List) {
        for (final item in errors) {
          if (item is Map) {
            final reason = item['reason'];
            if (reason is String && reason.trim().isNotEmpty) {
              out.add(reason.toLowerCase());
            }
          }
        }
      }
    }
    return out;
  }

  bool _shouldCreateNewOnUpdateError(drive.DetailedApiRequestError error) {
    final reasons = _reasons(error);
    return error.status == 400 ||
        error.status == 404 ||
        reasons.contains('notfound') ||
        reasons.contains('insufficientfilepermissions');
  }

  Future<List<DriveFile>> listFiles({required AppType type}) {
    return _withRetry((client) async {
      final api = drive.DriveApi(client);
      final result = await api.files.list(
        q: "mimeType='${_mimeFor(type)}' and trashed=false",
        orderBy: 'modifiedTime desc',
        pageSize: 100,
        includeItemsFromAllDrives: true,
        supportsAllDrives: true,
        spaces: 'drive',
        $fields: 'files($_driveFields)',
      );
      return (result.files ?? [])
          .map(
            (f) => DriveFile(
              id: f.id ?? '',
              name: f.name ?? 'Untitled',
              type: type,
              modifiedAt: f.modifiedTime ?? DateTime.now(),
              starred: f.starred ?? false,
              isFromDrive: true,
              mimeType: f.mimeType,
            ),
          )
          .toList();
    });
  }

  Future<List<DriveFile>> searchFiles(String query) {
    if (query.trim().isEmpty) return Future.value(const []);
    return _withRetry((client) async {
      final api = drive.DriveApi(client);
      final escaped = query.replaceAll("'", r"\'");
      final result = await api.files.list(
        // No MIME filter: search any file type so users find PDFs / images
        // / uploads in addition to native Docs / Sheets / Slides.
        q: "name contains '$escaped' and trashed=false",
        orderBy: 'modifiedTime desc',
        pageSize: 100,
        includeItemsFromAllDrives: true,
        supportsAllDrives: true,
        spaces: 'drive',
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
              isFromDrive: true,
              mimeType: f.mimeType,
            ),
          )
          .toList();
    });
  }

  Future<DriveFile> createFile({required AppType type, required String name}) {
    return _withRetry((client) async {
      final api = drive.DriveApi(client);
      final created = await api.files.create(
        drive.File()
          ..name = name
          ..mimeType = _mimeFor(type),
        supportsAllDrives: true,
        $fields: 'id,name,modifiedTime',
      );
      return DriveFile(
        id: created.id ?? '',
        name: created.name ?? name,
        type: type,
        modifiedAt: created.modifiedTime ?? DateTime.now(),
        starred: false,
        isFromDrive: true,
      );
    });
  }

  /// Renames a Drive file to match the local name.
  Future<void> syncFileName({
    required String driveFileId,
    required String name,
  }) {
    return _withRetry((client) async {
      final api = drive.DriveApi(client);
      await api.files.update(
        drive.File()..name = name,
        driveFileId,
        supportsAllDrives: true,
        $fields: 'id',
      );
    });
  }

  // ── Real content uploads ───────────────────────────────────────────────────

  /// Uploads plain text and asks Drive to convert it into a Google Doc.
  /// If [driveFileId] is supplied the existing Doc is overwritten in place,
  /// otherwise a new Doc is created and returned.
  Future<DriveFile> backupDoc({
    required String name,
    required String plainText,
    String? driveFileId,
  }) {
    return _withRetry((client) async {
      final api = drive.DriveApi(client);

      if (driveFileId != null && driveFileId.isNotEmpty) {
        try {
          final updated = await api.files.update(
            drive.File()..name = name,
            driveFileId,
            uploadMedia: _streamMedia(plainText, 'text/plain'),
            supportsAllDrives: true,
            $fields: 'id,name,modifiedTime',
          );
          return DriveFile(
            id: updated.id ?? driveFileId,
            name: updated.name ?? name,
            type: AppType.docs,
            modifiedAt: updated.modifiedTime ?? DateTime.now(),
            isFromDrive: true,
          );
        } on drive.DetailedApiRequestError catch (e) {
          if (!_shouldCreateNewOnUpdateError(e)) rethrow;
        }
      }

      final created = await api.files.create(
        drive.File()
          ..name = name
          ..mimeType = _mimeFor(AppType.docs),
        uploadMedia: _streamMedia(plainText, 'text/plain'),
        supportsAllDrives: true,
        $fields: 'id,name,modifiedTime',
      );
      return DriveFile(
        id: created.id ?? '',
        name: created.name ?? name,
        type: AppType.docs,
        modifiedAt: created.modifiedTime ?? DateTime.now(),
        isFromDrive: true,
      );
    });
  }

  /// Uploads a CSV string and converts it into a Google Sheet.
  Future<DriveFile> backupSheet({
    required String name,
    required String csv,
    String? driveFileId,
  }) {
    return _withRetry((client) async {
      final api = drive.DriveApi(client);

      if (driveFileId != null && driveFileId.isNotEmpty) {
        try {
          final updated = await api.files.update(
            drive.File()..name = name,
            driveFileId,
            uploadMedia: _streamMedia(csv, 'text/csv'),
            supportsAllDrives: true,
            $fields: 'id,name,modifiedTime',
          );
          return DriveFile(
            id: updated.id ?? driveFileId,
            name: updated.name ?? name,
            type: AppType.sheets,
            modifiedAt: updated.modifiedTime ?? DateTime.now(),
            isFromDrive: true,
          );
        } on drive.DetailedApiRequestError catch (e) {
          if (!_shouldCreateNewOnUpdateError(e)) rethrow;
        }
      }

      final created = await api.files.create(
        drive.File()
          ..name = name
          ..mimeType = _mimeFor(AppType.sheets),
        uploadMedia: _streamMedia(csv, 'text/csv'),
        supportsAllDrives: true,
        $fields: 'id,name,modifiedTime',
      );
      return DriveFile(
        id: created.id ?? '',
        name: created.name ?? name,
        type: AppType.sheets,
        modifiedAt: created.modifiedTime ?? DateTime.now(),
        isFromDrive: true,
      );
    });
  }

  /// Slides do not have a clean plain-text representation that converts back
  /// into a real presentation, so we create or rename a Drive presentation
  /// with the local title. Editing the deck still happens inside DockHub.
  Future<DriveFile> backupSlide({required String name, String? driveFileId}) {
    return _withRetry((client) async {
      final api = drive.DriveApi(client);
      if (driveFileId != null && driveFileId.isNotEmpty) {
        try {
          final updated = await api.files.update(
            drive.File()..name = name,
            driveFileId,
            supportsAllDrives: true,
            $fields: 'id,name,modifiedTime',
          );
          return DriveFile(
            id: updated.id ?? driveFileId,
            name: updated.name ?? name,
            type: AppType.slides,
            modifiedAt: updated.modifiedTime ?? DateTime.now(),
            isFromDrive: true,
          );
        } on drive.DetailedApiRequestError catch (e) {
          if (!_shouldCreateNewOnUpdateError(e)) rethrow;
        }
      }

      final created = await api.files.create(
        drive.File()
          ..name = name
          ..mimeType = _mimeFor(AppType.slides),
        supportsAllDrives: true,
        $fields: 'id,name,modifiedTime',
      );
      return DriveFile(
        id: created.id ?? '',
        name: created.name ?? name,
        type: AppType.slides,
        modifiedAt: created.modifiedTime ?? DateTime.now(),
        isFromDrive: true,
      );
    });
  }

  drive.Media _streamMedia(String content, String contentType) {
    final bytes = utf8.encode(content);
    final stream = Stream<List<int>>.fromIterable([bytes]);
    return drive.Media(stream, bytes.length, contentType: contentType);
  }

  // ── Imports / exports for opening Drive files in editors ──────────────────

  Future<String> _exportAsString(
    _AuthClient client,
    String driveFileId,
    String mimeType,
  ) async {
    final api = drive.DriveApi(client);
    final media = await api.files.export(
      driveFileId,
      mimeType,
      downloadOptions: drive.DownloadOptions.fullMedia,
    );
    if (media is! drive.Media) {
      throw const DriveException('Drive returned no content for this file.');
    }
    final bytes = await media.stream.fold<List<int>>(
      <int>[],
      (acc, chunk) => acc..addAll(chunk),
    );
    if (bytes.isEmpty) return '';
    // Strip a UTF-8 BOM if Drive included one (common for CSV exports).
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      return utf8.decode(bytes.sublist(3));
    }
    return utf8.decode(bytes);
  }

  /// Fetches the metadata (id + name + modifiedTime) for a single Drive file.
  Future<DriveFile> getMetadata({
    required AppType type,
    required String driveFileId,
  }) {
    return _withRetry((client) async {
      final api = drive.DriveApi(client);
      final file = await api.files.get(
        driveFileId,
        supportsAllDrives: true,
        $fields: _driveFields,
      ) as drive.File;
      return DriveFile(
        id: file.id ?? driveFileId,
        name: file.name ?? 'Untitled',
        type: type,
        modifiedAt: file.modifiedTime ?? DateTime.now(),
        starred: file.starred ?? false,
        isFromDrive: true,
      );
    });
  }

  /// Imports a Google Doc as plain text.
  Future<String> importDocText(String driveFileId) {
    return _withRetry(
      (client) => _exportAsString(client, driveFileId, 'text/plain'),
    );
  }

  /// Imports a Google Sheet as CSV.
  Future<String> importSheetCsv(String driveFileId) {
    return _withRetry(
      (client) => _exportAsString(client, driveFileId, 'text/csv'),
    );
  }

  /// Imports a Google Slides deck as plain text. Drive joins slides with
  /// a form-feed (`\f`) separator which is what we split on.
  Future<List<String>> importSlideTexts(String driveFileId) {
    return _withRetry((client) async {
      final raw = await _exportAsString(
        client,
        driveFileId,
        'text/plain',
      );
      if (raw.isEmpty) return const [];
      final parts = raw.split(''); // form feed
      // Some exports use blank-line separators instead.
      if (parts.length == 1) {
        return raw
            .split(RegExp(r'\n\s*\n'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
      }
      return parts.map((s) => s.trim()).toList();
    });
  }
}

enum DriveErrorCode {
  authExpired,
  permissionDenied,
  apiDisabled,
  quotaExceeded,
  notFound,
  unknown,
}

class DriveException implements Exception {
  final String message;
  final DriveErrorCode code;

  const DriveException(this.message, {this.code = DriveErrorCode.unknown});

  bool get needsReconnect => code == DriveErrorCode.authExpired;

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
