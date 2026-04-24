import 'package:flutter/material.dart';

import '../../models/app_type.dart';
import '../home/editor_screen.dart';

class DocsEditorScreen extends StatelessWidget {
  final String fileId;
  const DocsEditorScreen({super.key, required this.fileId});

  @override
  Widget build(BuildContext context) =>
      EditorScreen(type: AppType.docs, fileId: fileId);
}
