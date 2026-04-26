import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';

class GoogleAuthService {
  GoogleAuthService._();
  static final GoogleAuthService instance = GoogleAuthService._();

  static const _tokenKey = 'google_access_token';
  static const _driveScopes = [
    'https://www.googleapis.com/auth/drive',
    'https://www.googleapis.com/auth/documents',
    'https://www.googleapis.com/auth/spreadsheets',
    'https://www.googleapis.com/auth/presentations',
  ];
  static const _signInScopes = ['email', 'profile', ..._driveScopes];

  // iOS must receive the CLIENT_ID explicitly.
  // Android reads it automatically from google-services.json.
  static const _iosClientId =
      '24415954678-bjhqg3no48a0la5dh6euovqtrp77b2ni.apps.googleusercontent.com';

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    clientId: Platform.isIOS ? _iosClientId : null,
    scopes: _signInScopes,
  );
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<bool> _hasRequiredScopes({String? accessToken}) async {
    try {
      return await _googleSignIn.canAccessScopes(
        _driveScopes,
        accessToken: accessToken,
      );
    } catch (_) {
      // Some platforms/plugins may not expose scope introspection.
      return true;
    }
  }

  Future<bool> _ensureDriveScopesInteractive() async {
    try {
      final alreadyGranted = await _googleSignIn.canAccessScopes(_driveScopes);
      if (alreadyGranted) return true;
      return await _googleSignIn.requestScopes(_driveScopes);
    } catch (_) {
      return false;
    }
  }

  Future<UserCredential?> signInWithGoogle() async {
    final interactive = await _googleSignIn.signIn();
    final googleUser =
        interactive ??
        _googleSignIn.currentUser ??
        await _googleSignIn.signInSilently();
    if (googleUser == null) return null;

    final googleAuth = await googleUser.authentication;
    final accessToken = googleAuth.accessToken;
    final idToken = googleAuth.idToken;
    if (accessToken == null && idToken == null) {
      throw FirebaseAuthException(
        code: 'invalid-credential',
        message: 'Google sign-in did not return authentication tokens.',
      );
    }
    if (accessToken != null) {
      await _storage.write(key: _tokenKey, value: accessToken);
    }

    final credential = GoogleAuthProvider.credential(
      accessToken: accessToken,
      idToken: idToken,
    );
    final userCredential = await FirebaseAuth.instance.signInWithCredential(
      credential,
    );

    // Scope grant can fail/deny even when account auth succeeds.
    // Do not block app login; Drive actions will prompt again if needed.
    try {
      final hasDriveScopes = await _ensureDriveScopesInteractive();
      if (!hasDriveScopes) {
        await clearCachedToken();
      }
    } catch (_) {}

    return userCredential;
  }

  Future<String?> getAccessToken({bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final stored = await _storage.read(key: _tokenKey);
      if (stored != null && await _hasRequiredScopes(accessToken: stored)) {
        return stored;
      }
    }

    final account =
        _googleSignIn.currentUser ?? await _googleSignIn.signInSilently();
    if (account == null) return null;

    if (forceRefresh) {
      // Drop the cached token (which may have driven the 401) before re-asking.
      await account.clearAuthCache();
    }
    final auth = await account.authentication;
    final token = auth.accessToken;
    if (token == null) return null;
    if (!await _hasRequiredScopes(accessToken: token)) {
      await clearCachedToken();
      return null;
    }
    await _storage.write(key: _tokenKey, value: token);
    return token;
  }

  /// Clears the locally cached OAuth token. Use this when the Drive API
  /// returns 401 so the next call refreshes through `getAccessToken(forceRefresh: true)`.
  Future<void> clearCachedToken() async {
    await _storage.delete(key: _tokenKey);
  }

  /// Forces an interactive Google sign-in (showing the account chooser),
  /// refreshing the token + scope set. Use this when the silent refresh path
  /// in [getAccessToken] keeps returning expired/insufficient tokens.
  Future<String?> signInInteractive() async {
    try {
      // Drop any cached state that may be holding back a stale token.
      await _storage.delete(key: _tokenKey);
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
      final account = await _googleSignIn.signIn();
      if (account == null) return null;
      if (!await _ensureDriveScopesInteractive()) return null;
      final auth = await account.authentication;
      final token = auth.accessToken;
      if (token == null) return null;
      await _storage.write(key: _tokenKey, value: token);
      // Sync Firebase credentials so currentUser stays valid.
      try {
        final credential = GoogleAuthProvider.credential(
          accessToken: token,
          idToken: auth.idToken,
        );
        await FirebaseAuth.instance.signInWithCredential(credential);
      } catch (_) {
        // Already signed in or different account — ignore.
      }
      return token;
    } catch (_) {
      return null;
    }
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await FirebaseAuth.instance.signOut();
    await _storage.delete(key: _tokenKey);
  }

  Future<void> disconnect() async {
    try {
      await _googleSignIn.disconnect();
    } catch (_) {}
    await _storage.delete(key: _tokenKey);
  }

  bool get isGoogleUser =>
      FirebaseAuth.instance.currentUser?.providerData.any(
        (p) => p.providerId == 'google.com',
      ) ??
      false;
}
