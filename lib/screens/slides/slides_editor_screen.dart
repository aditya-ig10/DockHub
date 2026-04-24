import 'package:flutter/material.dart';

import '../../models/app_type.dart';
import '../home/editor_screen.dart';

class SlidesEditorScreen extends StatelessWidget {
  final String fileId;
  const SlidesEditorScreen({super.key, required this.fileId});

  @override
  Widget build(BuildContext context) =>
      EditorScreen(type: AppType.slides, fileId: fileId);
}
