import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../config/constants.dart';
import '../../models/app_type.dart';
import '../../providers/auth_provider.dart';
import '../../services/webview_cookie_service.dart';
import '../../widgets/loading_brute.dart';

class WebEditorScreen extends ConsumerStatefulWidget {
  final AppType? type;
  final String fileId;
  final String? fileName;
  /// If provided, [WebEditorScreen] loads this URL instead of inferring one
  /// from [type] + [fileId]. Used for the generic Drive preview surface.
  final String? overrideUrl;

  const WebEditorScreen({
    super.key,
    this.type,
    required this.fileId,
    this.fileName,
    this.overrideUrl,
  });

  @override
  ConsumerState<WebEditorScreen> createState() => _WebEditorScreenState();
}

class _WebEditorScreenState extends ConsumerState<WebEditorScreen> {
  WebViewController? _controller;
  bool _isLoading = true;
  String? _error;

  String _editorUrl() {
    if (widget.overrideUrl != null) return widget.overrideUrl!;
    switch (widget.type) {
      case AppType.sheets:
        return 'https://docs.google.com/spreadsheets/d/${widget.fileId}/edit?rm=minimal';
      case AppType.slides:
        return 'https://docs.google.com/presentation/d/${widget.fileId}/edit?rm=minimal';
      case AppType.docs:
      case null:
        return 'https://docs.google.com/document/d/${widget.fileId}/edit?rm=minimal';
    }
  }

  @override
  void initState() {
    super.initState();
    _initWebView();
  }

  Future<void> _initWebView() async {
    final googleAuth = ref.read(googleAuthServiceProvider);
    final token = await googleAuth.getAccessToken();
    if (!mounted) return;
    if (token == null) {
      setState(() {
        final label = widget.type?.label.toLowerCase() ?? 'drive';
        _error = 'Sign in with Google to open $label files.';
        _isLoading = false;
      });
      return;
    }
    await WebViewCookieService.injectGoogleCookies();
    if (!mounted) return;

    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(
        'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
          onWebResourceError: (e) {
            if (mounted) {
              setState(() {
                _error = 'Failed to load: ${e.description}';
                _isLoading = false;
              });
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(_editorUrl()));

    setState(() => _controller = controller);
  }

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final title = widget.fileName?.trim().isNotEmpty == true
        ? widget.fileName!.trim()
        : (widget.type?.singular ?? 'FILE');
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: Text(
          title,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.spaceMono(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: fg,
          ),
        ),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            if (_controller != null)
              WebViewWidget(controller: _controller!)
            else if (_error == null)
              const SizedBox.expand(),
            if (_error != null)
              Center(
                child: Container(
                  margin: const EdgeInsets.all(24),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    border: Border.all(color: border, width: 2),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_outline, size: 36, color: fg),
                      const SizedBox(height: 10),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.spaceMono(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: fg,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (_isLoading && _error == null)
              const Center(child: LoadingBrute()),
          ],
        ),
      ),
    );
  }
}
