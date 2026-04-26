import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class DocsDraft {
  final String fileId;
  final String title;
  final List<dynamic> deltaJson;
  final DateTime updatedAt;
  final String filePath;

  const DocsDraft({
    required this.fileId,
    required this.title,
    required this.deltaJson,
    required this.updatedAt,
    required this.filePath,
  });
}

class DocsDraftNotifier extends StateNotifier<Map<String, DocsDraft>> {
  DocsDraftNotifier() : super(const {}) {
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final docsDir = await _documentsDirectory();
    final files = docsDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.toLowerCase().endsWith('.json'))
        .toList();

    final loaded = <String, DocsDraft>{};
    for (final file in files) {
      try {
        final raw = await file.readAsString();
        final parsed = jsonDecode(raw);
        if (parsed is! Map<String, dynamic>) continue;

        final fileId = (parsed['id'] as String?)?.trim();
        final title = (parsed['title'] as String?)?.trim();
        final updatedRaw = parsed['updatedAt'] as String?;
        final deltaJsonRaw = parsed['delta'];
        if (fileId == null ||
            fileId.isEmpty ||
            title == null ||
            title.isEmpty ||
            deltaJsonRaw is! List) {
          continue;
        }

        loaded[fileId] = DocsDraft(
          fileId: fileId,
          title: title,
          deltaJson: deltaJsonRaw,
          updatedAt: DateTime.tryParse(updatedRaw ?? '') ?? DateTime.now(),
          filePath: file.path,
        );
      } catch (e) {
        debugPrint('Skipping invalid document file ${file.path}: $e');
      }
    }

    state = loaded;
  }

  Future<Directory> _baseStorageDirectory() async {
    if (Platform.isAndroid) {
      final external = await getExternalStorageDirectory();
      if (external != null) return external;
    }
    return getApplicationDocumentsDirectory();
  }

  Future<Directory> _documentsDirectory() async {
    final base = await _baseStorageDirectory();
    // All DockHub files live under <documents>/DockHub/
    final docsDir = Directory('${base.path}/DockHub/Docs');
    if (!await docsDir.exists()) {
      await docsDir.create(recursive: true);
    }
    return docsDir;
  }

  String _safeFileId(String fileId) {
    return fileId.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
  }

  Future<File> _documentFile(String fileId) async {
    final docsDir = await _documentsDirectory();
    final safeId = _safeFileId(fileId);
    return File('${docsDir.path}/$safeId.json');
  }

  Future<String> documentsDirectoryPath() async {
    final docsDir = await _documentsDirectory();
    return docsDir.path;
  }

  /// Returns a unique title by appending "(2)", "(3)" … if needed.
  String uniqueTitle(String base) {
    final normalised = base.trim().isEmpty ? 'Untitled Document' : base.trim();
    final existingTitles = state.values.map((d) => d.title).toSet();
    if (!existingTitles.contains(normalised)) return normalised;
    var i = 2;
    while (existingTitles.contains('$normalised ($i)')) {
      i++;
    }
    return '$normalised ($i)';
  }

  Future<bool> hasDocument(String fileId) async {
    if (state.containsKey(fileId)) return true;
    final file = await _documentFile(fileId);
    return file.exists();
  }

  Future<String?> documentPath(String fileId) async {
    final inState = state[fileId];
    if (inState != null && await File(inState.filePath).exists()) {
      return inState.filePath;
    }
    final file = await _documentFile(fileId);
    if (await file.exists()) return file.path;
    return null;
  }

  Future<void> save({
    required String fileId,
    required String title,
    required List<dynamic> deltaJson,
  }) async {
    final normalizedTitle = title.trim().isEmpty
        ? 'Untitled Document'
        : title.trim();
    final now = DateTime.now();
    final file = await _documentFile(fileId);
    final payload = <String, dynamic>{
      'id': fileId,
      'title': normalizedTitle,
      'updatedAt': now.toIso8601String(),
      'delta': deltaJson,
    };

    await file.writeAsString(jsonEncode(payload));

    state = {
      ...state,
      fileId: DocsDraft(
        fileId: fileId,
        title: normalizedTitle,
        deltaJson: deltaJson,
        updatedAt: now,
        filePath: file.path,
      ),
    };
  }

  Future<void> rename(String fileId, String title) async {
    final current = state[fileId];
    if (current == null) return;
    await save(fileId: fileId, title: title, deltaJson: current.deltaJson);
  }

  Future<void> delete(String fileId) async {
    final current = state[fileId];
    if (current != null) {
      final existing = File(current.filePath);
      if (await existing.exists()) {
        await existing.delete();
      }
    } else {
      final file = await _documentFile(fileId);
      if (await file.exists()) {
        await file.delete();
      }
    }

    final next = {...state}..remove(fileId);
    state = next;
  }

  String _sanitizeFileName(String value) {
    final trimmed = value.trim().isEmpty ? 'Document' : value.trim();
    return trimmed.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
  }

  String _plainTextFromDelta(List<dynamic> deltaJson) {
    final buffer = StringBuffer();
    for (final op in deltaJson) {
      if (op is! Map) continue;
      final insert = op['insert'];
      if (insert is String) buffer.write(insert);
    }
    return buffer.toString().trim();
  }

  Future<String?> exportPdf(String fileId) async {
    final draft = state[fileId];
    if (draft == null) return null;

    final docsDir = await _documentsDirectory();
    final exportDir = Directory('${docsDir.path}/Exports');
    if (!await exportDir.exists()) {
      await exportDir.create(recursive: true);
    }

    final plainText = _plainTextFromDelta(draft.deltaJson);
    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (context) => [
          pw.Text(
            draft.title,
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 14),
          pw.Text(
            plainText.isEmpty ? ' ' : plainText,
            style: const pw.TextStyle(fontSize: 12, lineSpacing: 2),
          ),
        ],
      ),
    );

    final stamp = DateTime.now().millisecondsSinceEpoch;
    final safeName = _sanitizeFileName(draft.title);
    final outFile = File('${exportDir.path}/${safeName}_$stamp.pdf');
    await outFile.writeAsBytes(await pdf.save());
    return outFile.path;
  }
}

final docsDraftProvider =
    StateNotifierProvider<DocsDraftNotifier, Map<String, DocsDraft>>(
      (ref) => DocsDraftNotifier(),
    );
