import 'package:flutter/material.dart';

import '../../models/app_type.dart';
import '../home/editor_screen.dart';

class SheetsEditorScreen extends StatelessWidget {
  final String fileId;
  const SheetsEditorScreen({super.key, required this.fileId});

  @override
  Widget build(BuildContext context) =>
      EditorScreen(type: AppType.sheets, fileId: fileId);
}
