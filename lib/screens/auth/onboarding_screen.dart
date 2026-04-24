import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../config/constants.dart';
import '../../widgets/neo_button.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _pages = [
    _OnboardPage(
      title: 'ONE APP.',
      subtitle: 'Google Docs, Sheets & Slides unified.',
      background: AppColors.accent,
      foreground: Colors.black,
    ),
    _OnboardPage(
      title: 'NEO BRUTAL.',
      subtitle: 'Bold UI. Zero clutter. Pure productivity.',
      background: Colors.black,
      foreground: AppColors.accent,
    ),
    _OnboardPage(
      title: "LET'S GO.",
      subtitle: 'Sign in with Google or email.',
      background: AppColors.lightBg,
      foreground: Colors.black,
    ),
  ];

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppKeys.onboardingDone, true);
    if (!mounted) return;
    context.go('/login');
  }

  void _next() {
    if (_page == _pages.length - 1) {
      _finish();
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = _pages[_page];
    final onBg = current.foreground;
    return Scaffold(
      backgroundColor: current.background,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: TextButton(
                  onPressed: _finish,
                  child: Text(
                    'SKIP',
                    style: GoogleFonts.spaceMono(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                      color: onBg,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (_, i) => _pages[i],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_pages.length, (i) {
                      final active = i == _page;
                      return Container(
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: active ? 22 : 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: active ? onBg : Colors.transparent,
                          border: Border.all(color: onBg, width: 2),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 20),
                  NeoButton(
                    label: _page == _pages.length - 1 ? 'GET STARTED' : 'NEXT',
                    fullWidth: true,
                    variant: current.background == AppColors.accent
                        ? NeoButtonVariant.primary
                        : NeoButtonVariant.accent,
                    onPressed: _next,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color background;
  final Color foreground;

  const _OnboardPage({
    required this.title,
    required this.subtitle,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Illustration(foreground: foreground),
          const SizedBox(height: 36),
          Text(
            title,
            style: GoogleFonts.bebasNeue(
              fontSize: 64,
              height: 1,
              letterSpacing: 3,
              color: foreground,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            subtitle,
            style: GoogleFonts.spaceMono(
              fontSize: 14,
              color: foreground,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _Illustration extends StatelessWidget {
  final Color foreground;
  const _Illustration({required this.foreground});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 180,
      child: Row(
        children: [
          Container(
            width: 70,
            height: 100,
            decoration: BoxDecoration(
              color: AppColors.accent,
              border: Border.all(color: foreground, width: 3),
            ),
          ),
          const SizedBox(width: 14),
          Container(
            width: 70,
            height: 140,
            decoration: BoxDecoration(
              border: Border.all(color: foreground, width: 3),
            ),
          ),
          const SizedBox(width: 14),
          Container(
            width: 70,
            height: 80,
            decoration: BoxDecoration(
              color: foreground,
              border: Border.all(color: foreground, width: 3),
            ),
          ),
        ],
      ),
    );
  }
}
