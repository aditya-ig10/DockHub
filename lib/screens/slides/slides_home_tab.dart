import 'package:flutter/material.dart';

import '../../models/app_type.dart';
import '../home/file_home_tab.dart';

class SlidesHomeTab extends StatelessWidget {
  const SlidesHomeTab({super.key});

  @override
  Widget build(BuildContext context) =>
      const FileHomeTab(type: AppType.slides);
}
