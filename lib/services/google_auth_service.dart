import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';

class GoogleAuthService {
  GoogleAuthService._();
  static final GoogleAuthService instance = GoogleAuthService._();

  static const _tokenKey = 'google_access_token';

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: const [
      'email',
      'profile',
      'https://www.googleapis.com/auth/drive.readonly',
      'https://www.googleapis.com/auth/documents',
      'https://www.googleapis.com/auth/spreadsheets.readonly',
      'https://www.googleapis.com/auth/presentations.readonly',
    ],
  );
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<UserCredential?> signInWithGoogle() async {
    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return null;

    final googleAuth = await googleUser.authentication;
    if (googleAuth.accessToken != null) {
      await _storage.write(key: _tokenKey, value: googleAuth.accessToken);
    }

    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    return FirebaseAuth.instance.signInWithCredential(credential);
  }

  Future<String?> getAccessToken() async {
    final stored = await _storage.read(key: _tokenKey);
    if (stored != null) return stored;

    final account =
        await _googleSignIn.signInSilently() ?? _googleSignIn.currentUser;
    if (account == null) return null;
    final auth = await account.authentication;
    if (auth.accessToken != null) {
      await _storage.write(key: _tokenKey, value: auth.accessToken);
    }
    return auth.accessToken;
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
