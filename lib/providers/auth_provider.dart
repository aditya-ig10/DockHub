import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../services/google_auth_service.dart';

final authServiceProvider = Provider<AuthService>((_) => AuthService());

final googleAuthServiceProvider =
    Provider<GoogleAuthService>((_) => GoogleAuthService.instance);

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges;
});

final currentUserProvider = Provider<AppUser?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return null;
  final fallback = (user.email ?? '').split('@').first;
  return AppUser(
    name: (user.displayName?.trim().isNotEmpty ?? false)
        ? user.displayName!.trim()
        : (fallback.isEmpty ? 'User' : fallback),
    email: user.email ?? '',
    photoUrl: user.photoURL,
  );
});
