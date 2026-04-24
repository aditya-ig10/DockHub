import 'package:flutter/material.dart';

import '../../models/app_type.dart';
import '../home/template_picker_screen.dart';

class DocsTemplatePickerScreen extends StatelessWidget {
  const DocsTemplatePickerScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const TemplatePickerScreen(type: AppType.docs);
}
