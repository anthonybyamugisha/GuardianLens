import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'screens/moderation_screen.dart';
import 'screens/pairing_screen.dart';
import 'services/api_client.dart';
import 'services/device_session.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppThemeMode.initialize();
  runApp(const GuardianLensChildApp());
}

class GuardianLensChildApp extends StatelessWidget {
  const GuardianLensChildApp({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppThemeMode.notifier,
      builder: (context, mode, _) => MaterialApp(
        title: 'GuardianLens',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: const Color(0xFF2563EB),
          useMaterial3: true,
        ),
        themeMode: mode,
        home: ChildAppRoot(httpClient: httpClient),
      ),
    );
  }
}

/// Sends the child to pairing until this device holds a valid credential.
class ChildAppRoot extends StatefulWidget {
  const ChildAppRoot({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  State<ChildAppRoot> createState() => _ChildAppRootState();
}

class _ChildAppRootState extends State<ChildAppRoot> {
  late final ChildApiClient _api = ChildApiClient(client: widget.httpClient);

  DeviceSession? _session;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final session = await DeviceSession.load();
    if (!mounted) return;
    setState(() {
      _session = session;
      _api.credential = session?.credential;
      _loading = false;
    });
  }

  void _onPaired() {
    _restore();
  }

  void _onUnpaired() {
    setState(() {
      _session = null;
      _api.credential = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final session = _session;
    if (session == null) {
      return PairingScreen(api: _api, onPaired: _onPaired);
    }

    return ModerationScreen(
      api: _api,
      session: session,
      onUnpaired: _onUnpaired,
    );
  }
}
