import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

class DashboardScreen extends StatelessWidget {
  DashboardScreen({
    super.key,
    required this.paired,
    required this.onAddDevice,
    required this.onDevices,
    required this.onMonitoring,
    required this.onAlerts,
    required this.onHistory,
    required this.onSettings,
    this.deviceCount = 0,
    this.onlineDevices = 0,
    this.alertCount = 0,
    this.deviceName,
    this.deviceLastSeen,
    this.lastSyncLabel,
    this.offline = false,
    this.onRefresh,
    this.recentActivity = const <HistoryEntry>[],
  });

  final bool paired;
  final VoidCallback onAddDevice;
  final VoidCallback onDevices;
  final VoidCallback onMonitoring;
  final VoidCallback onAlerts;
  final VoidCallback onHistory;
  final VoidCallback onSettings;
  final int deviceCount;
  final int onlineDevices;
  final int alertCount;
  final String? deviceName;
  final String? deviceLastSeen;
  final String? lastSyncLabel;
  final bool offline;
  final Future<void> Function()? onRefresh;
  final List<HistoryEntry> recentActivity;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'GuardianLens',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: context.colors.textFaint),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Dashboard',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.04,
                          color: context.colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: onAlerts,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: context.colors.surfaceFill,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Icon(Icons.notifications_none, size: 17, color: context.colors.textSecondary),
                      ),
                      if (alertCount > 0)
                        Positioned(
                          top: -2,
                          right: -2,
                          child: CircleAvatar(radius: 4, backgroundColor: AppColors.dangerRedLight),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: 8),
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.primaryBlue,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.person_outline, size: 17, color: Colors.white),
                ),
              ],
            ),
            SizedBox(height: 20),
            if (paired && (offline || lastSyncLabel != null))
              _SyncStatusBanner(
                label: lastSyncLabel ?? '',
                offline: offline,
                onRefresh: onRefresh,
              ),
            if (paired && (offline || lastSyncLabel != null))
              SizedBox(height: 12),
            Expanded(
              child: paired
                  ? SingleChildScrollView(
                      child: _DashboardData(
                        alertCount: alertCount,
                        deviceCount: deviceCount,
                        onlineDevices: onlineDevices,
                        deviceName: deviceName,
                        deviceLastSeen: deviceLastSeen,
                        recentActivity: recentActivity,
                        onHistory: onHistory,
                        onAlerts: onAlerts,
                      ),
                    )
                  : _DashboardEmpty(onAddDevice: onAddDevice),
            ),
            SizedBox(height: 12),
            Container(
              padding: EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: context.colors.borderSubtle)),
              ),
              child: Row(
                children: [
                  _DashboardNavItem(
                    icon: Icons.dashboard_outlined,
                    label: 'Dashboard',
                    active: true,
                    onTap: () {},
                  ),
                  _DashboardNavItem(icon: Icons.notifications_none, label: 'Alerts', onTap: onAlerts),
                  _DashboardNavItem(icon: Icons.history, label: 'History', onTap: onHistory),
                  _DashboardNavItem(icon: Icons.tune, label: 'Monitoring', onTap: onMonitoring),
                  _DashboardNavItem(icon: Icons.settings_outlined, label: 'Settings', onTap: onSettings),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SyncStatusBanner extends StatelessWidget {
  const _SyncStatusBanner({
    required this.label,
    required this.offline,
    required this.onRefresh,
  });

  final String label;
  final bool offline;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: offline ? context.colors.paleOrangeSurface : context.colors.surfaceFill,
        borderRadius: BorderRadius.circular(12),
        border: offline
            ? Border.all(color: AppColors.warningOrange.withValues(alpha: 0.35))
            : null,
      ),
      child: Row(
        children: [
          Icon(
            offline ? Icons.cloud_off_outlined : Icons.cloud_done_outlined,
            size: 17,
            color: offline ? AppColors.warningOrange : AppColors.successGreen,
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: offline ? AppColors.warningOrange : context.colors.textSecondary,
              ),
            ),
          ),
          if (onRefresh != null)
            TextButton(
              onPressed: () async => onRefresh!(),
              child: Text(
                'Retry',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryBlue,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DashboardNavItem extends StatelessWidget {
  _DashboardNavItem({
    required this.icon,
    required this.label,
    this.active = false,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: active ? AppColors.primaryBlue : context.colors.textFaint),
            SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: active ? AppColors.primaryBlue : context.colors.textFaint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardEmpty extends StatelessWidget {
  _DashboardEmpty({required this.onAddDevice});

  final VoidCallback onAddDevice;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: context.colors.paleBlueSurface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(Icons.people_outline, color: AppColors.primaryBlueLight, size: 30),
          ),
          SizedBox(height: 24),
          Text(
            'No devices yet',
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.035,
              color: context.colors.textPrimary,
            ),
          ),
          SizedBox(height: 12),
          Text(
            'Connect your child\u2019s device to see monitoring status and activity here.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.6, color: context.colors.textSecondary),
          ),
          SizedBox(height: 28),
          ElevatedButton.icon(
            onPressed: onAddDevice,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            icon: Icon(Icons.add, size: 17),
            label: Text('Add a child device', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class _DashboardData extends StatelessWidget {
  _DashboardData({
    required this.alertCount,
    required this.deviceCount,
    required this.onlineDevices,
    required this.recentActivity,
    required this.onHistory,
    required this.onAlerts,
    this.deviceName,
    this.deviceLastSeen,
  });

  final int alertCount;
  final int deviceCount;
  final int onlineDevices;
  final List<HistoryEntry> recentActivity;
  final VoidCallback onHistory;
  final VoidCallback onAlerts;
  final String? deviceName;
  final String? deviceLastSeen;

  @override
  Widget build(BuildContext context) {
    final allClear = alertCount == 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.primaryBlue,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Stack(
            children: [
              Positioned(
                top: -40,
                right: -32,
                child: Container(
                  width: 128,
                  height: 128,
                  decoration: BoxDecoration(
                    color: Color(0x1AFFFFFF),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              allClear ? 'All Clear' : 'Needs attention',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Color(0xBFFFFFFF)),
                            ),
                            SizedBox(height: 8),
                            Text(
                              allClear
                                  ? 'Monitoring is active and quiet.'
                                  : '$alertCount new alert${alertCount == 1 ? '' : 's'} to review.',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: Color(0x26FFFFFF),
                        child: Icon(Icons.shield_outlined, size: 19, color: Colors.white),
                      ),
                    ],
                  ),
                  SizedBox(height: 16),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: context.colors.cardBackground,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$deviceCount device${deviceCount == 1 ? '' : 's'} protected',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryBlue),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: onAlerts,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: context.colors.surfaceFill,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.notifications_none, size: 17, color: AppColors.successGreen),
                          Spacer(),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: context.colors.paleGreenBadge,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Today',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.successGreen),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 12),
                      Text(
                        '$alertCount',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: context.colors.textPrimary),
                      ),
                      Text(
                        'New Alerts',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: context.colors.textPrimary),
                      ),
                      SizedBox(height: 8),
                      Text(
                        alertCount == 0 ? 'Nothing flagged.' : 'Tap to review.',
                        style: TextStyle(fontSize: 10, color: context.colors.textFaint),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.colors.surfaceFill,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.smartphone, size: 17, color: AppColors.primaryBlueLight),
                        Spacer(),
                        Text(
                          onlineDevices > 0 ? '\u25CF Online' : '\u25CF Offline',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: onlineDevices > 0
                                ? AppColors.successGreen
                                : context.colors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12),
                    Text(
                      deviceName ?? 'No device',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.colors.textPrimary),
                    ),
                    SizedBox(height: 4),
                    Text(
                      deviceLastSeen ?? 'Waiting for first sync',
                      style: TextStyle(fontSize: 10, color: context.colors.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 12),
        Container(
          padding: EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.colors.cardBackground,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [AppShadows.card],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Activity Summary',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.colors.textPrimary),
                    ),
                  ),
                  GestureDetector(
                    onTap: onHistory,
                    child: Text(
                      'View all \u203a',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryBlue),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 16),
              if (recentActivity.isEmpty)
                Row(
                  children: [
                    Icon(Icons.shield_outlined, size: 16, color: context.colors.textFaint),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Nothing flagged yet. Activity from the child device will appear here.',
                        style: TextStyle(fontSize: 12, height: 1.5, color: context.colors.textSecondary),
                      ),
                    ),
                  ],
                )
              else
                for (var index = 0; index < recentActivity.length; index++) ...[
                  if (index > 0) SizedBox(height: 12),
                  _ActivityRow(
                    icon: recentActivity[index].icon,
                    title: recentActivity[index].event,
                    detail: '${recentActivity[index].app} \u00b7 ${recentActivity[index].detail}',
                    time: recentActivity[index].date == 'Today'
                        ? recentActivity[index].time
                        : recentActivity[index].date,
                  ),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ActivityRow extends StatelessWidget {
  _ActivityRow({
    required this.icon,
    required this.title,
    required this.detail,
    required this.time,
  });

  final IconData icon;
  final String title;
  final String detail;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: context.colors.paleBlueSurface,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 14, color: AppColors.primaryBlueLight),
        ),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.colors.textPrimary),
              ),
              SizedBox(height: 4),
              Text(
                detail,
                style: TextStyle(fontSize: 10, height: 1.6, color: context.colors.textSecondary),
              ),
              SizedBox(height: 4),
              Text(
                time,
                style: TextStyle(fontSize: 10, color: context.colors.textFaint),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
