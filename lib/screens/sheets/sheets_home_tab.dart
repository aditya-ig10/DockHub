import 'package:flutter/material.dart';

import '../../models/app_type.dart';
import '../home/file_home_tab.dart';

class SheetsHomeTab extends StatelessWidget {
  const SheetsHomeTab({super.key});

  @override
  Widget build(BuildContext context) =>
      const FileHomeTab(type: AppType.sheets);
}
