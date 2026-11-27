import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/api_client.dart';
import '../theme.dart';
import '../widgets/toggle.dart';

class AppDetailScreen extends StatefulWidget {
  AppDetailScreen({
    super.key,
    required this.app,
    required this.onChange,
    required this.onBack,
  });

  final MonitoredApp app;
  final Future<void> Function(MonitoredApp) onChange;
  final VoidCallback onBack;

  @override
  State<AppDetailScreen> createState() => _AppDetailScreenState();
}

class _AppDetailScreenState extends State<AppDetailScreen> {
  late Sensitivity _sensitivity;
  late bool _enabled;
  bool _saving = false;
  bool _saved = false;
  String? _error;
  Timer? _savedTimer;

  @override
  void initState() {
    super.initState();
    _sensitivity = widget.app.sensitivity;
    _enabled = widget.app.enabled;
  }

  @override
  void dispose() {
    _savedTimer?.cancel();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
      _saved = false;
    });
    try {
      await widget.onChange(
        widget.app.copyWith(sensitivity: _sensitivity, enabled: _enabled),
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = true;
      });
      _savedTimer?.cancel();
      _savedTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _saved = false);
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save monitoring changes.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _BackButton(onTap: widget.onBack),
                SizedBox(width: 12),
                Text(
                  'App settings',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.03,
                    color: context.colors.textPrimary,
                  ),
                ),
              ],
            ),
            SizedBox(height: 24),
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.colors.surfaceFill,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: context.colors.cardBackground,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(widget.app.icon, size: 24, color: widget.app.accentColor),
                  ),
                  SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.app.name,
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: context.colors.textPrimary),
                      ),
                      SizedBox(height: 2),
                      Text(
                        widget.app.description,
                        style: TextStyle(fontSize: 12, color: context.colors.textSecondary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(height: 20),
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.colors.cardBackground,
                border: Border.all(color: context.colors.borderSubtle),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Monitor this app',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.colors.textPrimary),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'When on, GuardianLens watches for risky content.',
                          style: TextStyle(fontSize: 12, color: context.colors.textFaint),
                        ),
                      ],
                    ),
                  ),
                  Toggle(on: _enabled, onChanged: () => setState(() => _enabled = !_enabled)),
                ],
              ),
            ),
            SizedBox(height: 20),
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.colors.blueSurface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.tune, size: 16, color: AppColors.primaryBlueLight),
                      SizedBox(width: 8),
                      Text(
                        'Device sensitivity',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.colors.textPrimary),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Applies to every monitored app on this device. '
                    '${_sensitivity.description}',
                    style: TextStyle(fontSize: 12, height: 1.6, color: context.colors.textSecondary),
                  ),
                  SizedBox(height: 12),
                  Row(
                    children: Sensitivity.values.map((level) {
                      final selected = _sensitivity == level;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: 4),
                          child: GestureDetector(
                            onTap: () => setState(() => _sensitivity = level),
                            child: Container(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: selected ? AppColors.primaryBlue : Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                level.label,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: selected ? Colors.white : context.colors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.dangerRedLight,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            Spacer(),
            if (_saved)
              Container(
                padding: EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: context.colors.softGreenSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check, size: 18, color: AppColors.successGreen),
                    SizedBox(width: 8),
                    Text(
                      'Settings saved',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.successGreen),
                    ),
                  ],
                ),
              )
            else
              ElevatedButton(
                onPressed: _saving ? null : _handleSave,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: context.colors.blueDisabled,
                  padding: EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                  shadowColor: AppColors.primaryBlue,
                ),
                child: Text(
                  _saving ? 'Saving...' : 'Save changes',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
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
