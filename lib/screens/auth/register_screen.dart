import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/neo_button.dart';
import '../../widgets/neo_text_field.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  int _strength = 0;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  int _calcStrength(String pw) {
    int s = 0;
    if (pw.length >= 6) s++;
    if (pw.length >= 10) s++;
    if (RegExp(r'[A-Z]').hasMatch(pw) && RegExp(r'[a-z]').hasMatch(pw)) s++;
    if (RegExp(r'[0-9!@#$%^&*]').hasMatch(pw)) s++;
    return s;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(authServiceProvider)
          .registerWithEmail(
            _email.text.trim(),
            _password.text,
            _name.text.trim(),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Verification email sent. Confirm your email before signing in.',
          ),
        ),
      );
      context.go('/verify-email');
    } on AuthException catch (e) {
      if (!mounted) return;
      _showError(e.message);
    } catch (e) {
      if (!mounted) return;
      _showError('Sign up failed. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _googleSignUp() async {
    setState(() => _busy = true);
    try {
      final cred = await ref.read(googleAuthServiceProvider).signInWithGoogle();
      if (cred == null) {
        if (mounted) {
          _showError('Google sign-in was cancelled.');
        }
        if (mounted) setState(() => _busy = false);
        return;
      }
      if (!mounted) return;
      context.go('/home/recent');
    } catch (e) {
      if (!mounted) return;
      _showError('Google sign-in failed. $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            12,
            24,
            24 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'JOIN UP.',
                  style: GoogleFonts.bebasNeue(
                    fontSize: 56,
                    height: 1,
                    letterSpacing: 3,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 28),
                NeoTextField(
                  controller: _name,
                  label: 'FULL NAME',
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Name required' : null,
                ),
                const SizedBox(height: 16),
                NeoTextField(
                  controller: _email,
                  label: 'EMAIL',
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Email required';
                    if (!v.contains('@')) return 'Invalid email';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                NeoTextField(
                  controller: _password,
                  label: 'PASSWORD',
                  obscureText: true,
                  onChanged: (v) =>
                      setState(() => _strength = _calcStrength(v)),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Password required';
                    if (v.length < 6) return 'Min 6 characters';
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                _StrengthMeter(strength: _strength),
                const SizedBox(height: 16),
                NeoTextField(
                  controller: _confirm,
                  label: 'CONFIRM PASSWORD',
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Confirm required';
                    if (v != _password.text) return 'Passwords do not match';
                    return null;
                  },
                ),
                const SizedBox(height: 24),
                NeoButton(
                  label: _busy ? 'CREATING…' : 'CREATE ACCOUNT',
                  fullWidth: true,
                  onPressed: _busy ? null : _submit,
                ),
                const SizedBox(height: 20),
                _OrDivider(),
                const SizedBox(height: 20),
                NeoButton(
                  label: 'SIGN UP WITH GOOGLE',
                  variant: NeoButtonVariant.secondary,
                  fullWidth: true,
                  onPressed: _busy ? null : _googleSignUp,
                ),
                const SizedBox(height: 24),
                Center(
                  child: TextButton(
                    onPressed: _busy ? null : () => context.pop(),
                    child: Text(
                      'ALREADY HAVE AN ACCOUNT? SIGN IN',
                      style: GoogleFonts.spaceMono(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                        color: fg,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StrengthMeter extends StatelessWidget {
  final int strength;
  const _StrengthMeter({required this.strength});

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(4, (i) {
            final filled = i < strength;
            return Expanded(
              child: Container(
                margin: EdgeInsets.only(right: i < 3 ? 4 : 0),
                height: 10,
                decoration: BoxDecoration(
                  color: filled
                      ? Theme.of(context).colorScheme.secondary
                      : Colors.transparent,
                  border: Border.all(color: fg, width: 2),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 6),
        Text(
          ['WEAK', 'OK', 'GOOD', 'STRONG', 'ELITE'][strength],
          style: GoogleFonts.spaceMono(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1,
            color: fg,
          ),
        ),
      ],
    );
  }
}

class _OrDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Row(
      children: [
        Expanded(child: Container(height: 2, color: fg)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'OR',
            style: GoogleFonts.spaceMono(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
              color: fg,
            ),
          ),
        ),
        Expanded(child: Container(height: 2, color: fg)),
      ],
    );
  }
}
