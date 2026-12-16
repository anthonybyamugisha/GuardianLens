import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/device_session.dart';

class ModerationScreen extends StatelessWidget {
  const ModerationScreen({
    super.key,
    required this.api,
    required this.session,
    required this.onUnpaired,
  });

  final ChildApiClient api;
  final DeviceSession session;
  final VoidCallback onUnpaired;

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.phone_android, size: 40, color: Color(0xFF0757C9)),
              SizedBox(height: 16),
              Text(
                'Screen protection runs on Android',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 8),
              Text(
                'Screen capture and on-device moderation require Android. '
                'Your child-safety dashboard is available here in the browser.',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF777483),
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
