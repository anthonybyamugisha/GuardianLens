import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/api_client.dart';
import '../theme.dart';
import '../widgets/fields.dart';

class PairingScreen extends StatefulWidget {
  PairingScreen({
    super.key,
    required this.api,
    required this.onSuccess,
    required this.onExpired,
    required this.onBack,
    this.onGenerate,
  });

  final ApiClient api;
  final VoidCallback onSuccess;
  final VoidCallback onExpired;
  final VoidCallback onBack;
  final void Function(String)? onGenerate;

  @override
  State<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends State<PairingScreen> {
  String _code = '------';
  int _seconds = 0;
  bool _loading = true;
  String? _error;
  DateTime? _expiresAt;
  Timer? _timer;
  bool _expiryHandled = false;

  @override
  void initState() {
    super.initState();
    _requestCode();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tick() {
    final expiresAt = _expiresAt;
    if (!mounted || expiresAt == null || _expiryHandled) return;
    final remaining = expiresAt.difference(DateTime.now()).inSeconds;
    final next = remaining <= 0 ? 0 : remaining;
    if (next != _seconds) {
      setState(() => _seconds = next);
    }
    if (next == 0) {
      _expiryHandled = true;
      _timer?.cancel();
      widget.onExpired();
    }
  }

  Future<void> _requestCode() async {
    setState(() {
      _loading = true;
      _error = null;
      _expiryHandled = false;
    });
    try {
      final data = await widget.api.issuePairingCode();
      if (!mounted) return;
      final code = (data['code'] as String?)?.trim() ?? '';
      final rawExpiry = data['expires_at'] as String?;
      final expiresAt = (rawExpiry == null ? null : DateTime.tryParse(rawExpiry))
              ?.toLocal() ??
          DateTime.now().add(const Duration(minutes: 10));
      final remaining = expiresAt.difference(DateTime.now()).inSeconds;
      setState(() {
        _code = code.isEmpty ? '------' : code;
        _expiresAt = expiresAt;
        _seconds = remaining <= 0 ? 0 : remaining;
        _loading = false;
      });
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      if (code.isNotEmpty) widget.onGenerate?.call(code);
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
        _error = 'Could not create a pairing code. Try again.';
      });
    }
  }

  Future<void> _copyCode() async {
    if (_loading || _code == '------') return;
    await Clipboard.setData(ClipboardData(text: _code));
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('Pairing code copied.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final minutes = (_seconds ~/ 60).toString().padLeft(2, '0');
    final remaining = (_seconds % 60).toString().padLeft(2, '0');
    final expired = !_loading && _seconds == 0;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 40, 24, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: _BackButton(onTap: widget.onBack),
            ),
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.colors.paleBlueSurface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(Icons.smartphone, color: AppColors.primaryBlueLight, size: 27),
            ),
            SizedBox(height: 20),
            Text(
              'Pair a new device',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.04,
                color: context.colors.textPrimary,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Use this code on your child\u2019s device to connect it securely.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, height: 1.6, color: context.colors.textSecondary),
            ),
            SizedBox(height: 32),
            Container(
              padding: EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: context.colors.blueSurface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Text(
                    'YOUR PAIRING CODE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.6,
                      color: AppColors.primaryBlueLight,
                    ),
                  ),
                  SizedBox(height: 12),
                  Container(
                    padding: EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                    decoration: BoxDecoration(
                      color: context.colors.cardBackground,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_loading)
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else
                          Text(
                            _code,
                            style: TextStyle(
                              fontSize: 27,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 3,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                        SizedBox(width: 12),
                        InkWell(
                          onTap: _copyCode,
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: context.colors.surfaceFill,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(Icons.copy, size: 15, color: context.colors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.schedule, size: 14),
                      SizedBox(width: 4),
                      Text(
                        _loading
                            ? 'Creating a secure code...'
                            : expired
                                ? 'Code expired'
                                : 'Expires in $minutes:$remaining',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: expired ? AppColors.dangerRedLight : AppColors.amber,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              SizedBox(height: 16),
              ErrorBanner(message: _error!),
            ],
            SizedBox(height: 32),
            Text(
              'How to connect',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: context.colors.textPrimary),
            ),
            SizedBox(height: 16),
            _Step(
              number: '1',
              title: 'Open GuardianLens',
              text: 'Download and open the app on your child\u2019s phone.',
            ),
            SizedBox(height: 16),
            _Step(
              number: '2',
              title: 'Enter the code',
              text: 'Type the code above when prompted on their device.',
            ),
            SizedBox(height: 32),
            PrimaryButton(
              label: 'I\u2019ve connected the device',
              icon: Icons.check_circle_outline,
              onPressed: widget.onSuccess,
            ),
            SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _loading ? null : _requestCode,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryBlue,
                  padding: EdgeInsets.symmetric(vertical: 14),
                  side: BorderSide(color: context.colors.blueChipBorder),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.refresh, size: 17),
                    SizedBox(width: 8),
                    Text(
                      expired ? 'Code expired — generate a new one' : 'Generate new code',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  _BackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        width: 36,
        height: 36,
        child: Icon(Icons.arrow_back, size: 20, color: context.colors.textSecondary),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  _Step({required this.number, required this.title, required this.text});

  final String number;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: context.colors.stepBlue,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryBlueLight),
          ),
        ),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.colors.textPrimary),
              ),
              SizedBox(height: 4),
              Text(
                text,
                style: TextStyle(fontSize: 12, height: 1.6, color: context.colors.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
