import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/fields.dart';

class AlertsScreen extends StatelessWidget {
  AlertsScreen({
    super.key,
    required this.alerts,
    required this.onSelectAlert,
    required this.onBack,
    this.loading = false,
    this.error,
    this.onRefresh,
  });

  final List<AlertItem> alerts;
  final ValueChanged<String> onSelectAlert;
  final VoidCallback onBack;
  final bool loading;
  final String? error;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final unresolved = alerts.where((alert) => !alert.isResolved).length;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                _BackButton(onTap: onBack),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'GuardianLens',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: context.colors.textFaint),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Alerts',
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
                Stack(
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
                    if (unresolved > 0)
                      Positioned(
                        top: -2,
                        right: -2,
                        child: CircleAvatar(radius: 4, backgroundColor: AppColors.dangerRedLight),
                      ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: 16),
          if (error != null)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: ErrorBanner(message: error!),
            ),
          SizedBox(height: 16),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : alerts.isEmpty
                    ? _EmptyAlerts(onRefresh: onRefresh)
                    : RefreshIndicator(
                        onRefresh: onRefresh ?? () async {},
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.symmetric(horizontal: 20),
                          itemCount: alerts.length,
                          separatorBuilder: (_, _) => SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final alert = alerts[index];
                            return _AlertCard(
                              alert: alert,
                              onTap: () => onSelectAlert(alert.id),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _EmptyAlerts extends StatelessWidget {
  _EmptyAlerts({this.onRefresh});

  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh ?? () async {},
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 40),
        children: [
          Icon(Icons.notifications_none, size: 40, color: context.colors.textPlaceholder),
          SizedBox(height: 16),
          Text(
            'No alerts yet',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: context.colors.textPrimary),
          ),
          SizedBox(height: 8),
          Text(
            'When monitoring flags risky content, it will show up here.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, height: 1.6, color: context.colors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  _AlertCard({required this.alert, required this.onTap});

  final AlertItem alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.colors.cardBackground,
          border: Border.all(color: context.colors.borderSubtle),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: context.colors.surfaceFill,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(alert.icon, size: 18, color: alert.accentColor),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          alert.app,
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.colors.textPrimary),
                        ),
                      ),
                      Text(
                        alert.time,
                        style: TextStyle(fontSize: 10, color: context.colors.textFaint),
                      ),
                    ],
                  ),
                  SizedBox(height: 4),
                  Text(
                    alert.title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: context.colors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    alert.detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: context.colors.textSecondary),
                  ),
                  SizedBox(height: 8),
                  Row(
                    children: [
                      SeverityBadge(severity: alert.severity),
                      if (alert.isResolved) ...[
                        SizedBox(width: 8),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: context.colors.softGreenSurface,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Resolved',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.successGreen,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(width: 8),
            Padding(
              padding: EdgeInsets.only(top: 4),
              child: Icon(Icons.chevron_right, size: 16, color: context.colors.textPlaceholder),
            ),
          ],
        ),
      ),
    );
  }
}

class SeverityBadge extends StatelessWidget {
  SeverityBadge({super.key, required this.severity});

  final Severity severity;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: severity.background(context.colors),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        severity.name[0].toUpperCase() + severity.name.substring(1),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: severity.color,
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
