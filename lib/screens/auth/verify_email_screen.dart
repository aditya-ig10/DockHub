import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../config/constants.dart';
import '../../widgets/neo_button.dart';

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  Timer? _pollTimer;
  bool _checking = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkVerification(silent: true);
    });
    _pollTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => _checkVerification(silent: true),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkVerification({bool silent = false}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (!mounted) return;
      context.go('/login');
      return;
    }

    if (!silent && mounted) setState(() => _checking = true);
    await user.reload();
    final refreshed = FirebaseAuth.instance.currentUser;

    if (!mounted) return;
    if (refreshed != null && refreshed.emailVerified) {
      context.go('/home/recent');
      return;
    }

    if (!silent) {
      setState(() => _checking = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Email not verified yet. Check your inbox and retry.'),
        ),
      );
    }
  }

  Future<void> _resendEmail() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (!mounted) return;
      context.go('/login');
      return;
    }

    setState(() => _sending = true);
    try {
      await user.sendEmailVerification();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Verification email sent again.')),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Could not resend email.')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _backToLogin() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final fg = Theme.of(context).colorScheme.onSurface;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(
          'VERIFY EMAIL',
          style: GoogleFonts.spaceMono(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.3,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 440),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border.all(color: border, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Theme.of(context).colorScheme.secondary,
                    offset: const Offset(6, 6),
                    blurRadius: 0,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'CHECK YOUR INBOX.',
                    style: GoogleFonts.bebasNeue(
                      fontSize: 44,
                      height: 1,
                      letterSpacing: 2,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'We sent a verification link to:',
                    style: GoogleFonts.spaceMono(
                      fontSize: 12,
                      color: fg.withValues(alpha: 0.75),
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: border, width: 2),
                    ),
                    child: Text(
                      user?.email ?? 'No signed-in user',
                      style: GoogleFonts.spaceMono(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: fg,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'You must verify your email before entering DockHub.',
                    style: GoogleFonts.spaceMono(
                      fontSize: 12,
                      color: fg,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  NeoButton(
                    label: _checking ? 'CHECKING…' : 'I VERIFIED MY EMAIL',
                    fullWidth: true,
                    onPressed: _checking ? null : () => _checkVerification(),
                  ),
                  const SizedBox(height: 10),
                  NeoButton(
                    label: _sending ? 'SENDING…' : 'RESEND VERIFICATION EMAIL',
                    variant: NeoButtonVariant.secondary,
                    fullWidth: true,
                    onPressed: _sending ? null : _resendEmail,
                  ),
                  const SizedBox(height: 10),
                  NeoButton(
                    label: 'BACK TO LOGIN',
                    variant: NeoButtonVariant.secondary,
                    fullWidth: true,
                    onPressed: _backToLogin,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
