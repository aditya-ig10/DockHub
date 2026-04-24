import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/app_type.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/onboarding_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/splash_screen.dart';
import '../screens/docs/docs_editor_screen.dart';
import '../screens/docs/docs_home_tab.dart';
import '../screens/docs/docs_template_picker_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/home/coming_soon_screen.dart';
import '../screens/home/search_screen.dart';
import '../screens/settings/about_screen.dart';
import '../screens/settings/profile_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/sheets/sheets_home_tab.dart';
import '../screens/sheets/sheets_template_picker_screen.dart';
import '../screens/slides/slides_home_tab.dart';
import '../screens/slides/slides_template_picker_screen.dart';

final GlobalKey<NavigatorState> _rootKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _shellKey = GlobalKey<NavigatorState>();

final appRouter = GoRouter(
  navigatorKey: _rootKey,
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: '/onboarding',
      builder: (context, state) => const OnboardingScreen(),
    ),
    GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
    GoRoute(path: '/register', builder: (context, state) => const RegisterScreen()),
    GoRoute(
      path: '/forgot-password',
      builder: (context, state) => const ForgotPasswordScreen(),
    ),
    ShellRoute(
      navigatorKey: _shellKey,
      builder: (context, state, child) => HomeShell(
        location: state.uri.toString(),
        child: child,
      ),
      routes: [
        GoRoute(
          path: '/home',
          redirect: (context, state) => '/home/docs',
        ),
        GoRoute(
          path: '/home/docs',
          pageBuilder: (context, state) => const NoTransitionPage(
            child: DocsHomeTab(),
          ),
        ),
        GoRoute(
          path: '/home/sheets',
          pageBuilder: (context, state) => const NoTransitionPage(
            child: SheetsHomeTab(),
          ),
        ),
        GoRoute(
          path: '/home/slides',
          pageBuilder: (context, state) => const NoTransitionPage(
            child: SlidesHomeTab(),
          ),
        ),
      ],
    ),
    GoRoute(
      path: '/editor/:type/:fileId',
      builder: (_, state) {
        final type = AppType.fromString(state.pathParameters['type']);
        final fileId = state.pathParameters['fileId'] ?? '';
        switch (type) {
          case AppType.docs:
            return DocsEditorScreen(
              fileId: fileId,
              templateKey: state.uri.queryParameters['template'],
            );
          case AppType.sheets:
            return const ComingSoonScreen(type: AppType.sheets);
          case AppType.slides:
            return const ComingSoonScreen(type: AppType.slides);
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
