import 'package:flutter/material.dart';

import '../../models/app_type.dart';
import '../home/template_picker_screen.dart';

class SlidesTemplatePickerScreen extends StatelessWidget {
  const SlidesTemplatePickerScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const TemplatePickerScreen(type: AppType.slides);
}
