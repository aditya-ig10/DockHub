import 'package:webview_cookie_manager/webview_cookie_manager.dart';
import 'dart:io';

import 'google_auth_service.dart';

class WebViewCookieService {
  static final WebviewCookieManager _manager = WebviewCookieManager();

  static Future<void> injectGoogleCookies() async {
    final token = await GoogleAuthService.instance.getAccessToken();
    if (token == null) return;
    await _manager.setCookies([
      Cookie('oauth_token', token)
        ..domain = '.google.com'
        ..path = '/'
        ..secure = true,
    ]);
  }

  static Future<void> clearCookies() => _manager.clearCookies();
}
