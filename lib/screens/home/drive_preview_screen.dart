import 'package:flutter/material.dart';

import 'web_editor_screen.dart';

/// Generic Drive preview surface. Loads the Drive viewer URL inside the
/// existing authenticated WebView so PDFs, images, ZIPs, and any other
/// non-editor file type renders the same way as on drive.google.com.
class DrivePreviewScreen extends StatelessWidget {
  final String fileId;
  final String? fileName;

  const DrivePreviewScreen({
    super.key,
    required this.fileId,
    this.fileName,
  });

  @override
  Widget build(BuildContext context) {
    return WebEditorScreen(
      fileId: fileId,
      fileName: fileName,
      // Drive's `/file/d/{id}/preview` URL renders an inline viewer for PDFs,
      // images, video and many other types. Falls back to a download prompt
      // when the file can't be inlined — same UX as the web Drive client.
      overrideUrl: 'https://drive.google.com/file/d/$fileId/preview',
    );
  }
}
