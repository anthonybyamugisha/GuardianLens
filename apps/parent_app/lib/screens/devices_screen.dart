import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/fields.dart';

class DevicesScreen extends StatelessWidget {
  DevicesScreen({
    super.key,
    required this.devices,
    required this.loading,
    required this.onAddDevice,
    required this.onDashboard,
    required this.onBack,
    this.onChildProfiles,
    this.error,
    this.onRevoke,
    this.onRefresh,
  });

  final List<DeviceItem> devices;
  final bool loading;
  final String? error;
  final VoidCallback onAddDevice;
  final VoidCallback? onChildProfiles;
  final VoidCallback onDashboard;
  final VoidCallback onBack;
  final ValueChanged<DeviceItem>? onRevoke;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final active = devices.where((device) => !device.isRevoked).toList();

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: onRefresh ?? () async {},
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(24, 20, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'GuardianLens',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: context.colors.textFaint),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Your children',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.04,
                          color: context.colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: onBack,
                    style: TextButton.styleFrom(
                      foregroundColor: context.colors.textSecondary,
                      padding: EdgeInsets.zero,
                      minimumSize: Size(0, 0),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text('Sign out', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
              SizedBox(height: 24),
              if (error != null) ...[
                ErrorBanner(message: error!),
                SizedBox(height: 16),
              ],
              if (loading)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (active.isEmpty)
                _EmptyDeviceCard(onAddDevice: onAddDevice)
              else ...[
                for (final device in active) ...[
                  _DeviceCard(
                    device: device,
                    onRevoke: onRevoke,
                  ),
                  SizedBox(height: 12),
                ],
              ],
              if (onChildProfiles != null) ...[
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: onChildProfiles,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: context.colors.cardBackground,
                      foregroundColor: AppColors.primaryBlue,
                      padding: EdgeInsets.symmetric(vertical: 12),
                      side: BorderSide(color: context.colors.blueChipBorder),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: Icon(Icons.child_care_outlined, size: 17),
                    label: Text('Manage child profiles', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  ),
                ),
                SizedBox(height: 12),
              ],
              SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onDashboard,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: context.colors.cardBackground,
                    foregroundColor: AppColors.primaryBlue,
                    padding: EdgeInsets.symmetric(vertical: 12),
                    side: BorderSide(color: context.colors.blueChipBorder),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.dashboard_outlined, size: 17),
                      SizedBox(width: 8),
                      Text('View dashboard', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: onAddDevice,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  icon: Icon(Icons.add, size: 18),
                  label: Text(
                    active.isEmpty ? 'Add Child' : 'Add Another Child',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              SizedBox(height: 16),
              Text(
                'You can add as many children as you need.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: context.colors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyDeviceCard extends StatelessWidget {
  _EmptyDeviceCard({required this.onAddDevice});

  final VoidCallback onAddDevice;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.colors.blueSurface,
        border: Border.all(color: context.colors.blueSurfaceBorder),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: context.colors.cardBackground,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.smartphone, color: AppColors.primaryBlueLight, size: 22),
              ),
              Spacer(),
              _Pill(
                label: 'No children',
                background: context.colors.surfaceFill,
                foreground: context.colors.textSecondary,
              ),
            ],
          ),
          SizedBox(height: 20),
          Text(
            'Add your first child',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: context.colors.textPrimary),
          ),
          SizedBox(height: 8),
          Text(
            'Pair your child\u2019s phone to start seeing safety alerts here.',
            style: TextStyle(fontSize: 14, height: 1.6, color: context.colors.textSecondary),
          ),
          SizedBox(height: 16),
          TextButton.icon(
            onPressed: onAddDevice,
            icon: Icon(Icons.qr_code_2, size: 16),
            label: Text('Add Child'),
          ),
        ],
      ),
    );
  }
}

class _DeviceCard extends StatelessWidget {
  _DeviceCard({required this.device, this.onRevoke});

  final DeviceItem device;
  final ValueChanged<DeviceItem>? onRevoke;

  @override
  Widget build(BuildContext context) {
    final online = device.isOnline;

    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.cardBackground,
        border: Border.all(color: context.colors.borderSubtle),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: context.colors.softGreenSurface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.smartphone, color: AppColors.primaryBlueLight, size: 19),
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
                      '${device.platformLabel} · ${device.lastSeenLabel}',
                      style: TextStyle(fontSize: 12, color: context.colors.textMuted),
                    ),
                  ],
                ),
              ),
              _Pill(
                label: online ? 'Online' : 'Offline',
                background: online ? context.colors.softGreenSurface : context.colors.surfaceFill,
                foreground: online ? AppColors.successGreen : context.colors.textSecondary,
              ),
            ],
          ),
          SizedBox(height: 12),
          Row(
            children: [
              _Pill(
                label: device.monitoringEnabled ? 'Monitoring on' : 'Monitoring paused',
                background: device.monitoringEnabled
                    ? context.colors.paleGreenSurface
                    : context.colors.paleAmberSurface,
                foreground: device.monitoringEnabled
                    ? AppColors.successGreen
                    : AppColors.warningOrange,
              ),
              SizedBox(width: 8),
              if (device.ruleVersion != null)
                _Pill(
                  label: device.ruleSynced
                      ? 'Rule v${device.ruleVersion} applied'
                      : 'Rule v${device.ruleVersion} pending',
                  background: context.colors.surfaceFill,
                  foreground: context.colors.textSecondary,
                ),
              Spacer(),
              if (onRevoke != null)
                TextButton(
                  onPressed: () => _confirmRevoke(context),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.dangerRedLight,
                    padding: EdgeInsets.zero,
                    minimumSize: Size(0, 0),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text('Unlink', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _confirmRevoke(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove child device?'),
        content: Text(
          '${device.name} will stop syncing and its credential will be cleared.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Unlink'),
          ),
        ],
      ),
    );
    if (confirmed == true) onRevoke?.call(device);
  }
}

class _Pill extends StatelessWidget {
  _Pill({required this.label, required this.background, required this.foreground});

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: foreground),
      ),
    );
  }
}
