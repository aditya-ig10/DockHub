import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import '../providers/docs_draft_provider.dart';

/// Listens for files shared/opened from other apps and imports them into
/// DockHub as new documents. Call [init] once when the app starts.
class IncomingFileHandler {
  IncomingFileHandler._();
  static final IncomingFileHandler instance = IncomingFileHandler._();

  StreamSubscription<List<SharedMediaFile>>? _sub;
  WidgetRef? _ref;
  GlobalKey<NavigatorState>? _navKey;

  /// Called once in main.dart (or home widget) to start listening.
  void init(WidgetRef ref, GlobalKey<NavigatorState> navKey) {
    _ref = ref;
    _navKey = navKey;
    _sub?.cancel();

    // Handles file opened while app is already running (foreground).
    _sub = ReceiveSharingIntent.instance.getMediaStream().listen(
      _handleFiles,
      onError: (e) => debugPrint('ShareIntent err: $e'),
    );

    // Handles file that launched the app cold.
    ReceiveSharingIntent.instance
        .getInitialMedia()
        .then(_handleFiles)
        .catchError((e) => debugPrint('Initial share err: $e'));
  }

  void dispose() {
    _sub?.cancel();
  }

  Future<void> _handleFiles(List<SharedMediaFile> files) async {
    if (files.isEmpty) return;
    final ref = _ref;
    final navKey = _navKey;
    if (ref == null || navKey == null) return;

    for (final media in files) {
      if (media.path.isEmpty) continue;
      await _importFile(media.path, ref, navKey);
    }

    // Clear so we don't re-import on next app resume.
    ReceiveSharingIntent.instance.reset();
  }

  Future<void> _importFile(
    String path,
    WidgetRef ref,
    GlobalKey<NavigatorState> navKey,
  ) async {
    final file = File(path);
    if (!await file.exists()) return;

    final ext = path.toLowerCase().split('.').last;
    final supportedEditable = {'docx', 'doc', 'txt', 'rtf', 'md', 'csv'};
    final supportedViewable = {'pdf', 'xlsx', 'xls', 'pptx', 'ppt', 'png', 'jpg', 'jpeg', 'gif', 'bmp', 'webp'};

    if (!supportedEditable.contains(ext) && !supportedViewable.contains(ext)) {
      _showSnack(navKey, 'Unsupported file type (.$ext).');
      return;
    }

    // For non-text files (PDF, spreadsheets, slides, images) just open as view-only.
    if (!supportedEditable.contains(ext)) {
      final route = '/home/docs'; // fallback to home for now
      _pushRoute(navKey, route);
      return;
    }

    // Read text content from the file.
    String content;
    try {
      content = await file.readAsString();
    } catch (_) {
      content = '(Could not read file content)';
    }

    final baseName = path.split('/').last.replaceAll(RegExp(r'\.\w+$'), '');
    final notifier = ref.read(docsDraftProvider.notifier);
    final title = notifier.uniqueTitle(baseName);
    final fileId = 'imported_${DateTime.now().millisecondsSinceEpoch}';

    // Save as a plain-text quill delta.
    await notifier.save(
      fileId: fileId,
      title: title,
      deltaJson: [
        {'insert': '$content\n'},
      ],
    );

    // Navigate to the editor — use the router directly to avoid BuildContext
    // across async gap. The GoRouter instance is accessible via the navigator key.
    final encodedName = Uri.encodeQueryComponent(title);
    final route = '/editor/docs/$fileId?name=$encodedName&mode=edit';
    _pushRoute(navKey, route);
  }

  void _pushRoute(GlobalKey<NavigatorState> navKey, String route) {
    final navContext = navKey.currentContext;
    if (navContext != null) {
      GoRouter.of(navContext).push(route);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = navKey.currentContext;
      if (ctx != null) {
        GoRouter.of(ctx).push(route);
      }
    });
  }

  void _showSnack(GlobalKey<NavigatorState> navKey, String msg) {
    final ctx = navKey.currentContext;
    if (ctx == null) return;
    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(msg)));
  }
}
