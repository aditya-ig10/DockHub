import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/app_type.dart';
import '../models/editor_mode.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/onboarding_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/splash_screen.dart';
import '../screens/auth/verify_email_screen.dart';
import '../screens/docs/docs_editor_screen.dart';
import '../screens/docs/docs_home_tab.dart';
import '../screens/docs/docs_template_picker_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/home/coming_soon_screen.dart';
import '../screens/home/recent_tab.dart';
import '../screens/home/search_screen.dart';
import '../screens/settings/about_screen.dart';
import '../screens/settings/profile_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/sheets/sheets_editor_screen.dart';
import '../screens/sheets/sheets_home_tab.dart';
import '../screens/sheets/sheets_template_picker_screen.dart';
import '../screens/slides/slides_editor_screen.dart';
import '../screens/slides/slides_home_tab.dart';
import '../screens/slides/slides_template_picker_screen.dart';

final GlobalKey<NavigatorState> _rootKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _shellKey = GlobalKey<NavigatorState>();

const _publicRoutes = <String>{
  '/splash',
  '/onboarding',
  '/login',
  '/register',
  '/forgot-password',
  '/verify-email',
};

final appRouter = GoRouter(
  navigatorKey: _rootKey,
  initialLocation: '/splash',
  refreshListenable: _AuthRefreshNotifier(),
  redirect: (context, state) {
    final loc = state.matchedLocation;
    if (loc == '/splash' || loc == '/onboarding') return null;

    final user = FirebaseAuth.instance.currentUser;
    final isLoggedIn = user != null;
    final isPublic = _publicRoutes.contains(loc);

    if (!isLoggedIn && !isPublic) return '/login';

    final isEmailUser =
        user != null &&
        user.providerData.any((p) => p.providerId == 'password');
    final needsVerification = isLoggedIn && isEmailUser && !user.emailVerified;

    // Block app access for unverified email/password accounts.
    if (needsVerification && loc != '/verify-email') {
      return '/verify-email';
    }

    if (isLoggedIn && !needsVerification && loc == '/verify-email') {
      return '/home/recent';
    }

    if (isLoggedIn && isPublic && loc != '/verify-email') {
      return '/home/recent';
    }
    return null;
  },
  routes: [
    GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
    GoRoute(
      path: '/onboarding',
      builder: (context, state) => const OnboardingScreen(),
    ),
    GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),
    GoRoute(
      path: '/forgot-password',
      builder: (context, state) => const ForgotPasswordScreen(),
    ),
    GoRoute(
      path: '/verify-email',
      builder: (context, state) => const VerifyEmailScreen(),
    ),
    ShellRoute(
      navigatorKey: _shellKey,
      builder: (context, state, child) =>
          HomeShell(location: state.uri.toString(), child: child),
      routes: [
        GoRoute(path: '/home', redirect: (context, state) => '/home/recent'),
        GoRoute(
          path: '/home/recent',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: RecentTab()),
        ),
        GoRoute(
          path: '/home/docs',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: DocsHomeTab()),
        ),
        GoRoute(
          path: '/home/sheets',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: SheetsHomeTab()),
        ),
        GoRoute(
          path: '/home/slides',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: SlidesHomeTab()),
        ),
      ],
    ),
    GoRoute(
      path: '/editor/:type/:fileId',
      builder: (_, state) {
        final type = AppType.fromString(state.pathParameters['type']);
        final fileId = state.pathParameters['fileId'] ?? '';
        final fileName = state.uri.queryParameters['name'];
        final mode = EditorMode.fromString(state.uri.queryParameters['mode']);
        switch (type) {
          case AppType.docs:
            return DocsEditorScreen(
              fileId: fileId,
              templateKey: state.uri.queryParameters['template'],
              initialName: fileName,
              mode: mode,
            );
          case AppType.sheets:
            return SheetsEditorScreen(
              fileId: fileId,
              fileName: fileName,
              mode: mode,
            );
          case AppType.slides:
            return SlidesEditorScreen(
              fileId: fileId,
              fileName: fileName,
              mode: mode,
            );
        }
      },
    ),
    GoRoute(
      path: '/templates/:type',
      builder: (_, state) {
        final type = AppType.fromString(state.pathParameters['type']);
        switch (type) {
          case AppType.docs:
            return const DocsTemplatePickerScreen();
          case AppType.sheets:
            return const SheetsTemplatePickerScreen();
          case AppType.slides:
            return const SlidesTemplatePickerScreen();
        }
      },
    ),
    GoRoute(
      path: '/coming-soon/:type',
      builder: (_, state) {
        final type = AppType.fromString(state.pathParameters['type']);
        return ComingSoonScreen(type: type);
      },
    ),
    GoRoute(path: '/search', builder: (context, state) => const SearchScreen()),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
      routes: [
        GoRoute(
          path: 'profile',
          builder: (context, state) => const ProfileScreen(),
        ),
        GoRoute(
          path: 'about',
          builder: (context, state) => const AboutScreen(),
        ),
      ],
    ),
  ],
);

class _AuthRefreshNotifier extends ChangeNotifier {
  late final StreamSubscription<User?> _sub;

  _AuthRefreshNotifier() {
    notifyListeners();
    _sub = FirebaseAuth.instance.userChanges().listen((_) {
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
