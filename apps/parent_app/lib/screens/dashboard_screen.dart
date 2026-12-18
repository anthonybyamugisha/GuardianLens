import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../theme.dart';

class DashboardScreen extends StatefulWidget {
  DashboardScreen({
    super.key,
    required this.paired,
    required this.onAddDevice,
    required this.onDevices,
    required this.onMonitoring,
    required this.onAlerts,
    required this.onHistory,
    required this.onSettings,
    this.onChildProfiles,
    this.deviceCount = 0,
    this.onlineDevices = 0,
    this.alertCount = 0,
    this.deviceName,
    this.deviceLastSeen,
    this.lastSyncLabel,
    this.offline = false,
    this.onRefresh,
    this.activity = const <HistoryEntry>[],
  });

  final bool paired;
  final VoidCallback onAddDevice;
  final VoidCallback onDevices;
  final VoidCallback? onChildProfiles;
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
  final List<HistoryEntry> activity;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _searchController = TextEditingController();
  String _appFilter = 'All apps';
  Severity? _severityFilter;
  ActivityRange _range = ActivityRange.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Single source of truth for the activity list, charts and CSV export.
  List<HistoryEntry> get _filteredActivity => filterHistory(
        widget.activity,
        query: _searchController.text,
        app: _appFilter == 'All apps' ? null : _appFilter,
        severity: _severityFilter,
        range: _range,
      );

  Future<void> _showReportDialog() async {
    final entries = _filteredActivity;
    final csv = activityCsv(entries);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Export activity report'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${entries.length} event${entries.length == 1 ? '' : 's'} '
                'in the current filter.',
              ),
              const SizedBox(height: 10),
              Container(
                height: 220,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: dialogContext.colors.surfaceFill,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Scrollbar(
                  child: SingleChildScrollView(
                    child: SelectableText(
                      csv,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: csv));
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('CSV copied to clipboard.')),
              );
            },
            icon: const Icon(Icons.copy_all_outlined, size: 16),
            label: const Text('Copy CSV'),
          ),
        ],
      ),
    );
  }

  Widget _filterDropdown<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: context.colors.textFaint,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: context.colors.cardBackground,
            border: Border.all(color: context.colors.borderInput),
            borderRadius: BorderRadius.circular(10),
          ),
          child: DropdownButton<T>(
            value: value,
            isExpanded: true,
            underline: const SizedBox(),
            items: items,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _activityFilters() {
    final apps = distinctActivityApps(widget.activity);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.colors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [AppShadows.card],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: context.colors.surfaceFill,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.search, size: 16, color: context.colors.textFaint),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      isCollapsed: true,
                      hintText: 'Search activity...',
                      hintStyle: TextStyle(
                        fontSize: 12,
                        color: context.colors.textPlaceholder,
                      ),
                      border: InputBorder.none,
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      color: context.colors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _filterDropdown<String>(
                  label: 'App / device',
                  value: _appFilter,
                  items: [
                    const DropdownMenuItem(
                      value: 'All apps',
                      child: Text('All apps'),
                    ),
                    for (final app in apps)
                      DropdownMenuItem(value: app, child: Text(app)),
                  ],
                  onChanged: (value) =>
                      setState(() => _appFilter = value ?? 'All apps'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _filterDropdown<String>(
                  label: 'Severity',
                  value: _severityFilter?.label ?? 'All',
                  items: [
                    const DropdownMenuItem(value: 'All', child: Text('All')),
                    for (final severity in Severity.values)
                      DropdownMenuItem(
                        value: severity.label,
                        child: Text(severity.label),
                      ),
                  ],
                  onChanged: (value) => setState(() {
                    _severityFilter = value == null || value == 'All'
                        ? null
                        : Severity.values.firstWhere(
                            (item) => item.label == value,
                            orElse: () => Severity.low,
                          );
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _filterDropdown<ActivityRange>(
                  label: 'Date',
                  value: _range,
                  items: [
                    for (final range in ActivityRange.values)
                      DropdownMenuItem(
                        value: range,
                        child: Text(activityRangeLabel(range)),
                      ),
                  ],
                  onChanged: (value) =>
                      setState(() => _range = value ?? ActivityRange.all),
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: OutlinedButton.icon(
                  onPressed: _showReportDialog,
                  icon: const Icon(Icons.file_download_outlined, size: 16),
                  label: const Text('Export CSV'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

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
                  onTap: widget.onAlerts,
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
                      if (widget.alertCount > 0)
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
            if (widget.paired && (widget.offline || widget.lastSyncLabel != null))
              _SyncStatusBanner(
                label: widget.lastSyncLabel ?? '',
                offline: widget.offline,
                onRefresh: widget.onRefresh,
              ),
            if (widget.paired && (widget.offline || widget.lastSyncLabel != null))
              SizedBox(height: 12),
            Expanded(
              child: widget.paired
                  ? SingleChildScrollView(
                      child: _DashboardData(
                        alertCount: widget.alertCount,
                        deviceCount: widget.deviceCount,
                        onlineDevices: widget.onlineDevices,
                        deviceName: widget.deviceName,
                        deviceLastSeen: widget.deviceLastSeen,
                        activity: _filteredActivity,
                        filters: _activityFilters(),
                        onExport: _showReportDialog,
                        onHistory: widget.onHistory,
                        onAlerts: widget.onAlerts,
                        onAddAnotherChild: widget.onAddDevice,
                        onChildren: widget.onDevices,
                        onChildProfiles: widget.onChildProfiles,
                      ),
                    )
                  : _DashboardEmpty(onAddDevice: widget.onAddDevice),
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
                  _DashboardNavItem(
                    icon: Icons.notifications_none,
                    label: 'Alerts',
                    onTap: widget.onAlerts,
                  ),
                  _DashboardNavItem(
                    icon: Icons.history,
                    label: 'History',
                    onTap: widget.onHistory,
                  ),
                  _DashboardNavItem(
                    icon: Icons.tune,
                    label: 'Monitoring',
                    onTap: widget.onMonitoring,
                  ),
                  _DashboardNavItem(
                    icon: Icons.settings_outlined,
                    label: 'Settings',
                    onTap: widget.onSettings,
                  ),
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
            'No children yet',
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
            label: Text('Add Child', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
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
    required this.activity,
    required this.filters,
    required this.onExport,
    required this.onHistory,
    required this.onAlerts,
    required this.onAddAnotherChild,
    required this.onChildren,
    this.onChildProfiles,
    this.deviceName,
    this.deviceLastSeen,
  });

  final int alertCount;
  final int deviceCount;
  final int onlineDevices;
  final List<HistoryEntry> activity;
  final Widget filters;
  final Future<void> Function() onExport;
  final VoidCallback onHistory;
  final VoidCallback onAlerts;
  final VoidCallback onAddAnotherChild;
  final VoidCallback onChildren;
  final VoidCallback? onChildProfiles;
  final String? deviceName;
  final String? deviceLastSeen;

  @override
  Widget build(BuildContext context) {
    final allClear = alertCount == 0;
    final recent = activity.take(5).toList(growable: false);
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
                      '$deviceCount child${deviceCount == 1 ? '' : 'ren'} device${deviceCount == 1 ? '' : 's'} protected',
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
              child: OutlinedButton.icon(
                onPressed: onAddAnotherChild,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryBlue,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  side: BorderSide(color: context.colors.blueChipBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 17),
                label: const Text(
                  'Add Another Child',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (onChildProfiles != null)
              OutlinedButton(
                onPressed: onChildProfiles,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryBlue,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  side: BorderSide(color: context.colors.blueChipBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Profiles',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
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
        filters,
        SizedBox(height: 12),
        _ActivityChart(activity: activity, onExport: onExport),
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
              if (recent.isEmpty)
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
                for (var index = 0; index < recent.length; index++) ...[
                  if (index > 0) SizedBox(height: 12),
                  _ActivityRow(
                    icon: recent[index].icon,
                    title: recent[index].event,
                    detail: '${recent[index].app} \u00b7 ${recent[index].detail}',
                    time: recent[index].date == 'Today'
                        ? recent[index].time
                        : recent[index].date,
                  ),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ActivityChart extends StatelessWidget {
  const _ActivityChart({required this.activity, required this.onExport});

  final List<HistoryEntry> activity;
  final Future<void> Function() onExport;

  @override
  Widget build(BuildContext context) {
    final days = activityByDay(activity);
    final peak = days.fold<int>(
      0,
      (largest, point) => point.count > largest ? point.count : largest,
    );
    final scale = peak == 0 ? 1 : peak;
    final bySeverity = activityBySeverity(activity);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [AppShadows.card],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Activity trends',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.colors.textPrimary,
                  ),
                ),
              ),
              Text(
                '${activity.length} in view',
                style: TextStyle(fontSize: 11, color: context.colors.textFaint),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onExport,
                child: const Icon(Icons.download_outlined,
                    size: 17, color: AppColors.primaryBlue),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 118,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final point in days)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            '${point.count}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: context.colors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Flexible(
                            child: Container(
                              width: double.infinity,
                              height: (point.count / scale * 70)
                                  .clamp(4.0, 70.0)
                                  .toDouble(),
                              decoration: BoxDecoration(
                                color: point.count == 0
                                    ? context.colors.borderSubtle
                                    : AppColors.primaryBlueLight,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            point.label,
                            style: TextStyle(
                              fontSize: 9,
                              color: context.colors.textFaint,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'By severity',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: context.colors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          for (final level in Severity.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 48,
                    child: Text(
                      level.label,
                      style: TextStyle(
                        fontSize: 10,
                        color: context.colors.textSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: context.colors.surfaceFill,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: activity.isEmpty
                              ? 0
                              : (bySeverity[level] ?? 0) / activity.length,
                          child: Container(
                            decoration: BoxDecoration(
                              color: level.color,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 24,
                    child: Text(
                      '${bySeverity[level] ?? 0}',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: context.colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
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
