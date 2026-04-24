import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../config/constants.dart';
import '../../models/app_type.dart';
import '../../providers/mock_data_provider.dart';
import '../../widgets/loading_brute.dart';

class EditorScreen extends ConsumerStatefulWidget {
  final AppType type;
  final String fileId;

  const EditorScreen({super.key, required this.type, required this.fileId});

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  late final WebViewController _webController;
  bool _loading = true;
  bool _editingName = false;
  late final TextEditingController _nameCtrl;

  @override
  void initState() {
    super.initState();
    final files = ref.read(allMockFilesProvider);
    final file = files.firstWhere(
      (f) => f.id == widget.fileId,
      orElse: () => files.first,
    );
    _nameCtrl = TextEditingController(text: file.name);

    _webController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) => setState(() => _loading = true),
          onPageFinished: (_) => setState(() => _loading = false),
        ),
      )
      ..loadRequest(Uri.parse(widget.type.editorUrl));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final fg = Theme.of(context).colorScheme.onSurface;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: _editingName
            ? TextField(
                controller: _nameCtrl,
                autofocus: true,
                onSubmitted: (_) => setState(() => _editingName = false),
                style: GoogleFonts.spaceMono(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: fg,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              )
            : GestureDetector(
                onTap: () => setState(() => _editingName = true),
                child: Text(
                  _nameCtrl.text,
                  style: GoogleFonts.spaceMono(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: fg,
                  ),
                ),
              ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () {},
          ),
          IconButton(
            icon: const Icon(Icons.more_vert),
            onPressed: () {},
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _webController),
          if (_loading)
            Container(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: const LoadingBrute(label: 'LOADING EDITOR…'),
            ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border(top: BorderSide(color: border, width: 2)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                _footerChip('324 WORDS'),
                const SizedBox(width: 10),
                _footerChip('100%'),
                const Spacer(),
                _footerChip('SAVED 2 MIN AGO'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _footerChip(String label) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: fg, width: 1.5),
      ),
      child: Text(
        label,
        style: GoogleFonts.spaceMono(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
          color: fg,
        ),
      ),
    );
  }
}
