import 'package:flutter/material.dart';

import '../models.dart';
import '../services/api_client.dart';
import '../theme.dart';
import '../widgets/fields.dart';
import '../widgets/toggle.dart';

class SettingsSubScreen extends StatelessWidget {
  SettingsSubScreen({
    super.key,
    required this.title,
    required this.onBack,
    required this.child,
  });

  final String title;
  final VoidCallback onBack;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _BackButton(onTap: onBack),
                SizedBox(width: 12),
                Text(
                  title,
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
            child,
          ],
        ),
      ),
    );
  }
}

class SettingsDevicesScreen extends StatelessWidget {
  SettingsDevicesScreen({
    super.key,
    required this.devices,
    required this.loading,
    required this.error,
    required this.onRefresh,
    required this.onManage,
    required this.onAddDevice,
    required this.onBack,
  });

  final List<DeviceItem> devices;
  final bool loading;
  final String? error;
  final Future<void> Function() onRefresh;
  final VoidCallback onManage;
  final VoidCallback onAddDevice;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SettingsSubScreen(
      title: 'Children\u2019s devices',
      onBack: onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (loading)
            const Center(child: CircularProgressIndicator())
          else if (devices.isEmpty)
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.colors.blueSurface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(Icons.phonelink_erase, size: 20, color: context.colors.textSecondary),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No children linked yet. Add Child to start monitoring.',
                      style: TextStyle(fontSize: 13, height: 1.5, color: context.colors.textSecondary),
                    ),
                  ),
                ],
              ),
            )
          else
            for (final device in devices) ...[
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.colors.blueSurface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: context.colors.cardBackground,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.smartphone, color: AppColors.primaryBlueLight, size: 20),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            device.name,
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.colors.textPrimary),
                          ),
                          SizedBox(height: 4),
                          Text(
                            '${device.platformLabel} · ${device.isOnline ? 'Connected' : (device.lastSeenLabel)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: device.isOnline ? AppColors.successGreen : context.colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      device.isOnline ? Icons.check_circle : Icons.cloud_off,
                      size: 18,
                      color: device.isOnline ? AppColors.successGreen : context.colors.textFaint,
                    ),
                  ],
                ),
              ),
              SizedBox(height: 10),
            ],
          if (error != null) ...[
            SizedBox(height: 4),
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.colors.paleRedSurface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                error!,
                style: TextStyle(fontSize: 12, color: AppColors.dangerRedLight),
              ),
            ),
          ],
          SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onRefresh,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryBlue,
                    padding: EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: Icon(Icons.refresh, size: 17),
                  label: Text('Refresh', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onManage,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryBlue,
                    padding: EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: Icon(Icons.tune, size: 17),
                  label: Text('Manage', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
          SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: onAddDevice,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            icon: Icon(Icons.add, size: 17),
            label: Text('Add Child', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class SettingsToggleRow extends StatelessWidget {
  SettingsToggleRow({
    super.key,
    required this.title,
    required this.detail,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String detail;
  final bool value;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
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
                  title,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.colors.textPrimary),
                ),
                SizedBox(height: 4),
                Text(
                  detail,
                  style: TextStyle(fontSize: 12, height: 1.6, color: context.colors.textSecondary),
                ),
              ],
            ),
          ),
          SizedBox(width: 12),
          Toggle(on: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({
    super.key,
    required this.onBack,
    required this.pushEnabled,
    required this.emailSummariesEnabled,
    required this.emailSummaryFrequency,
    required this.onChange,
  });

  final VoidCallback onBack;
  final bool pushEnabled;
  final bool emailSummariesEnabled;
  final String emailSummaryFrequency;

  /// Persists all three choices to the parent's account.
  final Future<void> Function({
    required bool push,
    required bool summary,
    required String frequency,
  }) onChange;

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  late bool _push = widget.pushEnabled;
  late bool _summary = widget.emailSummariesEnabled;
  late String _frequency = widget.emailSummaryFrequency;
  bool _saving = false;
  String? _error;

  Future<void> _update({
    required bool push,
    required bool summary,
    String? frequency,
  }) async {
    if (_saving) return;
    final nextFrequency = frequency ?? _frequency;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onChange(
        push: push,
        summary: summary,
        frequency: nextFrequency,
      );
      if (!mounted) return;
      setState(() {
        _push = push;
        _summary = summary;
        _frequency = nextFrequency;
        _saving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save your notification settings.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SettingsSubScreen(
      title: 'Notifications',
      onBack: widget.onBack,
      child: Column(
        children: [
          if (_error != null) ...[
            ErrorBanner(message: _error!),
            SizedBox(height: 12),
          ],
          Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: SettingsToggleRow(
              title: 'Push notifications',
              detail: 'Real-time alerts for concerning activity',
              value: _push,
              onChanged: () => _update(push: !_push, summary: _summary),
            ),
          ),
          SettingsToggleRow(
            title: 'Email summaries',
            detail: 'A digest of recent activity and alerts',
            value: _summary,
            onChanged: () => _update(push: _push, summary: !_summary),
          ),
          if (_summary) ...[
            const SizedBox(height: 16),
            Text(
              'Summary frequency',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.colors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final option in ['daily', 'weekly'])
                  ChoiceChip(
                    label: Text(option == 'daily' ? 'Daily' : 'Weekly'),
                    selected: _frequency == option,
                    onSelected: _saving
                        ? null
                        : (_) => _update(
                              push: _push,
                              summary: _summary,
                              frequency: option,
                            ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class PrivacySettingsScreen extends StatefulWidget {
  const PrivacySettingsScreen({
    super.key,
    required this.onBack,
    required this.paused,
    required this.canPause,
    required this.onToggleMonitoring,
    required this.onDeleteAccount,
  });

  final VoidCallback onBack;
  final bool paused;
  final bool canPause;

  /// Applies the new state to every active device in the family.
  final Future<void> Function(bool enabled) onToggleMonitoring;

  /// Deletes the account after the parent confirms their password.
  final Future<void> Function(String password) onDeleteAccount;

  @override
  State<PrivacySettingsScreen> createState() => _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState extends State<PrivacySettingsScreen> {
  late bool _paused = widget.paused;
  bool _busy = false;
  bool _confirmDelete = false;
  String? _error;
  final _passwordController = TextEditingController();

  @override
  void didUpdateWidget(covariant PrivacySettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_busy && oldWidget.paused != widget.paused) {
      setState(() => _paused = widget.paused);
    }
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _toggleMonitoring() async {
    final enabled = !_paused;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onToggleMonitoring(enabled);
      if (!mounted) return;
      setState(() {
        _paused = !enabled;
        _busy = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not update monitoring. Try again.';
      });
    }
  }

  Future<void> _deleteAccount() async {
    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _error = 'Enter your password to confirm deletion.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onDeleteAccount(password);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not delete the account. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SettingsSubScreen(
      title: 'Data & privacy',
      onBack: widget.onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            ErrorBanner(message: _error!),
            SizedBox(height: 12),
          ],
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.colors.cardBackground,
              border: Border.all(color: context.colors.borderSubtle),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Pause monitoring',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.colors.textPrimary),
                ),
                SizedBox(height: 4),
                Text(
                  'Temporarily stop monitoring all children\u2019s devices. Resume at any time.',
                  style: TextStyle(fontSize: 12, height: 1.6, color: context.colors.textSecondary),
                ),
                if (!widget.canPause) ...[
                  SizedBox(height: 8),
                  Text(
                    'Add Child first.',
                    style: TextStyle(fontSize: 11, color: context.colors.textFaint),
                  ),
                ],
                SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _busy || !widget.canPause ? null : _toggleMonitoring,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _paused ? context.colors.softGreenSurface : context.colors.buttonGrey,
                    disabledBackgroundColor: context.colors.blueDisabled,
                    foregroundColor: _paused ? AppColors.successGreen : AppColors.primaryBlue,
                    padding: EdgeInsets.symmetric(vertical: 12),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    _busy
                        ? 'Updating...'
                        : _paused
                            ? 'Resume monitoring'
                            : 'Pause monitoring',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 16),
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.colors.redCard,
              border: Border.all(color: context.colors.redCardBorder),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Delete account',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.dangerRedLight),
                ),
                SizedBox(height: 4),
                Text(
                  'Permanently remove your account, devices, and history.',
                  style: TextStyle(fontSize: 12, height: 1.6, color: context.colors.textSecondary),
                ),
                SizedBox(height: 16),
                if (_confirmDelete) ...[
                  GLField(
                    label: 'Confirm with password',
                    icon: Icons.lock_outline,
                    placeholder: 'Your account password',
                    obscure: true,
                    controller: _passwordController,
                  ),
                  SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _busy ? null : () => setState(() => _confirmDelete = false),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: context.colors.cardBackground,
                            foregroundColor: context.colors.textSecondary,
                            padding: EdgeInsets.symmetric(vertical: 10),
                            side: BorderSide(color: context.colors.borderInput),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: Text('Cancel', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _busy ? null : _deleteAccount,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.dangerRedLight,
                            disabledBackgroundColor: context.colors.blueDisabled,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            elevation: 0,
                          ),
                          child: Text('Delete permanently', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ],
                  ),
                ] else
                  ElevatedButton(
                    onPressed: () => setState(() => _confirmDelete = true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.colors.redSurface,
                      foregroundColor: AppColors.dangerRedLight,
                      padding: EdgeInsets.symmetric(vertical: 12),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text('Delete account', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
          ),
        ],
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
