import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../config/constants.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await Future.delayed(const Duration(milliseconds: 1600));
    if (!mounted) return;
    final prefs = await SharedPreferences.getInstance();
    final done = prefs.getBool(AppKeys.onboardingDone) ?? false;
    if (!mounted) return;
    if (!done) {
      context.go('/onboarding');
      return;
    }
    final isLoggedIn = FirebaseAuth.instance.currentUser != null;
    context.go(isLoggedIn ? '/home/recent' : '/login');
  }

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    final accent = Theme.of(context).colorScheme.secondary;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          Positioned(
            top: -80,
            left: -80,
            child:
                Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(
                    color: accent,
                    border: Border.all(color: fg, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: Theme.of(context).shadowColor,
                        offset: const Offset(6, 6),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                ).animate().slideX(
                  begin: -0.4,
                  end: 0,
                  duration: 520.ms,
                  curve: Curves.easeOutBack,
                ),
          ),
          Positioned(
            right: -40,
            bottom: 50,
            child:
                Container(
                  width: 170,
                  height: 170,
                  decoration: BoxDecoration(
                    border: Border.all(color: fg, width: 3),
                    color: Colors.transparent,
                  ),
                ).animate().slideY(
                  begin: 0.25,
                  end: 0,
                  duration: 560.ms,
                  curve: Curves.easeOutCubic,
                ),
          ),
          Center(
            child:
                Container(
                      width: 320,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 26,
                        vertical: 28,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        border: Border.all(color: fg, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: accent,
                            offset: const Offset(8, 8),
                            blurRadius: 0,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            AppStrings.appName,
                            style: GoogleFonts.bebasNeue(
                              fontSize: 62,
                              letterSpacing: 7,
                              color: fg,
                              height: 1,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            AppStrings.tagline,
                            style: GoogleFonts.spaceMono(
                              fontSize: 11,
                              color: fg,
                              letterSpacing: 1.6,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _PulseDot(
                                color: accent,
                                delayMs: 0,
                                borderColor: fg,
                              ),
                              const SizedBox(width: 8),
                              _PulseDot(
                                color: accent,
                                delayMs: 120,
                                borderColor: fg,
                              ),
                              const SizedBox(width: 8),
                              _PulseDot(
                                color: accent,
                                delayMs: 240,
                                borderColor: fg,
                              ),
                            ],
                          ),
                        ],
                      ),
                    )
                    .animate()
                    .scale(
                      begin: const Offset(0.86, 0.86),
                      end: const Offset(1, 1),
                      duration: 450.ms,
                      curve: Curves.easeOutBack,
                    )
                    .fadeIn(duration: 360.ms),
          ),
        ],
      ),
    );
  }
}

class _PulseDot extends StatelessWidget {
  const _PulseDot({
    required this.color,
    required this.delayMs,
    required this.borderColor,
  });

  final Color color;
  final int delayMs;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            border: Border.all(color: borderColor, width: 1),
          ),
        )
        .animate(
          delay: Duration(milliseconds: delayMs),
          onPlay: (controller) => controller.repeat(reverse: true),
        )
        .scaleXY(begin: 0.8, end: 1.15, duration: 520.ms)
        .fade(begin: 0.45, end: 1, duration: 520.ms);
  }
}
