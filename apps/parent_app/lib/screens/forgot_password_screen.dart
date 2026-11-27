import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../theme.dart';
import '../widgets/fields.dart';

enum _ResetStep { request, confirm, done }

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    required this.api,
    required this.onBack,
  });

  final ApiClient api;
  final VoidCallback onBack;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _tokenController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  _ResetStep _step = _ResetStep.request;
  bool _loading = false;
  String? _error;

  static final _emailRegExp = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _emailController.dispose();
    _tokenController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  String get _email => _emailController.text.trim().toLowerCase();

  Future<void> _requestCode() async {
    final email = _email;
    if (!_emailRegExp.hasMatch(email)) {
      setState(() => _error = 'Please enter a valid email address.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.api.requestPasswordReset(email);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _step = _ResetStep.confirm;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not send the reset code. Try again.';
      });
    }
  }

  Future<void> _confirmReset() async {
    final token = _tokenController.text.trim();
    final password = _passwordController.text;
    if (token.isEmpty) {
      setState(() => _error = 'Enter the reset code from your email.');
      return;
    }
    if (password.length < 8) {
      setState(() => _error = 'Password must be at least 8 characters.');
      return;
    }
    if (password != _confirmController.text) {
      setState(() => _error = 'The passwords do not match.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.api.confirmPasswordReset(
        email: _email,
        token: token,
        newPassword: password,
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _step = _ResetStep.done;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not reset your password. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final heading = switch (_step) {
      _ResetStep.request => 'Forgot\npassword?',
      _ResetStep.confirm => 'Choose a new\npassword',
      _ResetStep.done => 'Password\nreset',
    };
    final subtitle = switch (_step) {
      _ResetStep.request =>
        'Enter the email linked to your account and we’ll send you a reset code.',
      _ResetStep.confirm =>
        'Enter the code from your email, then choose a new password.',
      _ResetStep.done =>
        'Your password has been reset. Sign in with your new password.',
    };

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 64),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              heading,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 30,
                height: 1.15,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.045,
                color: context.colors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.6,
                color: context.colors.textSecondary,
              ),
            ),
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: context.colors.cardBackground,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [AppShadows.form],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_step == _ResetStep.request) ...[
                    GLField(
                      label: 'Email address',
                      icon: Icons.mail_outline,
                      type: TextInputType.emailAddress,
                      placeholder: 'hello@guardianlens.com',
                      controller: _emailController,
                    ),
                  ] else if (_step == _ResetStep.confirm) ...[
                    GLField(
                      label: 'Reset code from email',
                      icon: Icons.vpn_key_outlined,
                      placeholder: 'Paste the code here',
                      controller: _tokenController,
                    ),
                    const SizedBox(height: 14),
                    GLField(
                      label: 'New password',
                      icon: Icons.lock_outline,
                      placeholder: 'At least 8 characters',
                      obscure: true,
                      controller: _passwordController,
                    ),
                    const SizedBox(height: 14),
                    GLField(
                      label: 'Confirm new password',
                      icon: Icons.lock_outline,
                      placeholder: 'Repeat the new password',
                      obscure: true,
                      controller: _confirmController,
                    ),
                  ] else
                    const Icon(
                      Icons.check_circle_outline,
                      size: 44,
                      color: AppColors.successGreen,
                    ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    ErrorBanner(message: _error!),
                  ],
                  const SizedBox(height: 20),
                  PrimaryButton(
                    label: switch (_step) {
                      _ResetStep.request => 'Send reset code',
                      _ResetStep.confirm => 'Reset password',
                      _ResetStep.done => 'Back to log in',
                    },
                    icon: switch (_step) {
                      _ResetStep.request => Icons.mail_outlined,
                      _ResetStep.confirm => Icons.check_circle_outline,
                      _ResetStep.done => Icons.arrow_back,
                    },
                    loading: _loading,
                    onPressed: switch (_step) {
                      _ResetStep.request => _requestCode,
                      _ResetStep.confirm => _confirmReset,
                      _ResetStep.done => widget.onBack,
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            TextButton(
              onPressed: widget.onBack,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryBlueLight,
              ),
              child: const Text(
                'Back to log in',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
