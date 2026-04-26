import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../config/constants.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/neo_button.dart';
import '../../widgets/neo_text_field.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      final cred = await ref
          .read(authServiceProvider)
          .signInWithEmail(_email.text.trim(), _password.text);
      if (!mounted) return;
      final user = cred.user;
      if (user != null &&
          user.providerData.any((p) => p.providerId == 'password') &&
          !user.emailVerified) {
        context.go('/verify-email');
        return;
      }
      context.go('/home/recent');
    } on AuthException catch (e) {
      if (!mounted) return;
      _showError(e.message);
    } catch (e) {
      if (!mounted) return;
      _showError('Sign in failed. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _googleSignIn() async {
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
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            24,
            24,
            24 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.appName,
                  style: GoogleFonts.bebasNeue(
                    fontSize: 22,
                    letterSpacing: 4,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  'SIGN IN.',
                  style: GoogleFonts.bebasNeue(
                    fontSize: 56,
                    height: 1,
                    letterSpacing: 3,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 28),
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
                  obscureText: _obscure,
                  textInputAction: TextInputAction.done,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Password required';
                    if (v.length < 6) return 'Min 6 characters';
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _busy
                        ? null
                        : () => context.push('/forgot-password'),
                    child: Text(
                      'FORGOT PASSWORD?',
                      style: GoogleFonts.spaceMono(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                NeoButton(
                  label: _busy ? 'SIGNING IN…' : 'SIGN IN',
                  fullWidth: true,
                  onPressed: _busy ? null : _signIn,
                ),
                const SizedBox(height: 20),
                _OrDivider(),
                const SizedBox(height: 20),
                NeoButton(
                  label: 'CONTINUE WITH GOOGLE',
                  fullWidth: true,
                  variant: NeoButtonVariant.secondary,
                  leading: _GoogleG(),
                  onPressed: _busy ? null : _googleSignIn,
                ),
                const SizedBox(height: 24),
                Center(
                  child: TextButton(
                    onPressed: _busy ? null : () => context.push('/register'),
                    child: Text(
                      "DON'T HAVE AN ACCOUNT? CREATE ACCOUNT",
                      style: GoogleFonts.spaceMono(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                        color: Theme.of(context).colorScheme.onSurface,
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

class _GoogleG extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border.all(
          color: Theme.of(context).colorScheme.onSurface,
          width: 2,
        ),
      ),
      child: Text(
        'G',
        style: GoogleFonts.bebasNeue(
          fontSize: 16,
          color: Theme.of(context).colorScheme.onSurface,
          height: 1,
        ),
      ),
    );
  }
}
