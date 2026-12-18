import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/api_client.dart';
import '../services/device_session.dart';
import '../services/screen_capture.dart';
import '../widgets/brand_logo.dart';
import 'qr_scanner_screen.dart';

/// Real onboarding shell for an unpaired child device:
/// welcome, pairing, Android permissions, and completion.
class SetupFlow extends StatefulWidget {
  const SetupFlow({super.key, required this.api, required this.onComplete});

  final ChildApiClient api;
  final VoidCallback onComplete;

  @override
  State<SetupFlow> createState() => _SetupFlowState();
}

class _SetupFlowState extends State<SetupFlow> with WidgetsBindingObserver {
  static const _capture = ScreenCapture();

  int _step = 0;
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();

  bool _isConnecting = false;
  String? _error;
  DeviceSession? _pairedSession;
  bool _accessibilityGranted = false;
  bool _usageGranted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _codeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _step == 3) {
      unawaited(_refreshPermissions());
    }
  }

  String get _normalisedCode =>
      _codeController.text.replaceAll(RegExp('[^A-Za-z0-9]'), '').toUpperCase();

  String get _formattedCode {
    final code = _normalisedCode;
    if (code.length == 10 && code.startsWith('GL')) {
      return 'GL-${code.substring(2, 6)}-${code.substring(6)}';
    }
    return code;
  }

  void _goToStep(int step) {
    setState(() => _step = step);
    if (step == 3) {
      unawaited(_refreshPermissions());
    }
  }

  Future<void> _refreshPermissions() async {
    final results = await Future.wait<bool>([
      _capture.isAccessibilityEnabled(),
      _capture.hasUsageAccess(),
    ]);
    if (!mounted) return;
    setState(() {
      _accessibilityGranted = results[0];
      _usageGranted = results[1];
    });
  }

  Future<void> _ensureRemovalProtection() async {
    var active = await _capture.isDeviceAdminActive();
    if (!active) {
      active = await _capture.activateDeviceAdmin();
    }
    if (active) {
      await _capture.setUninstallBlocked(true);
    }
    if (!mounted) return;
    await _refreshPermissions();
  }

  Future<void> _connect() async {
    final code = _normalisedCode;
    final name = _nameController.text.trim();

    if (code.length < 8) {
      setState(
        () => _error = 'Scan or enter the full pairing code from the parent app.',
      );
      return;
    }
    if (name.isEmpty) {
      setState(() => _error = 'Enter your child\u2019s name first.');
      return;
    }

    setState(() {
      _isConnecting = true;
      _error = null;
    });

    try {
      final paired = await widget.api.redeemPairingCode(code: code, name: name);
      final session = DeviceSession.fromPairedDevice(paired);
      await session.save();
      widget.api.credential = session.credential;

      if (!mounted) return;
      setState(() {
        _isConnecting = false;
        _pairedSession = session;
        _step = 3;
      });
      unawaited(_refreshPermissions());
      unawaited(_ensureRemovalProtection());
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isConnecting = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isConnecting = false;
        _error = 'Could not connect right now. Please try again.';
      });
    }
  }

  Future<void> _scanQrCode() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );
    if (!mounted || code == null) return;
    _codeController.value = TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
    // The scanner only returns a validated pairing code, so continue straight
    // to naming the child once the code has been auto-filled.
    setState(() {
      _error = null;
      _step = 2;
    });
  }

  void _continueFromCode() {
    if (_normalisedCode.length < 8) {
      setState(() => _error = 'Scan or enter the full code from the parent app.');
      return;
    }
    setState(() {
      _error = null;
      _step = 2;
    });
  }

  Future<void> _openAccessibility() async {
    await _capture.openAccessibilitySettings();
    if (mounted) {
      unawaited(_refreshPermissions());
    }
  }

  Future<void> _openUsageAccess() async {
    await _capture.openUsageAccess();
    if (mounted) {
      unawaited(_refreshPermissions());
    }
  }

  void _advanceFromPermissions() {
    if (!_accessibilityGranted) {
      unawaited(_openAccessibility());
      return;
    }
    if (!_usageGranted) {
      unawaited(_openUsageAccess());
      return;
    }
    _goToStep(4);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final frameWidth = math.max(
          0.0,
          math.min(390.0, constraints.maxWidth - 40),
        );
        final frameHeight = math.max(760.0, constraints.maxHeight - 48);

        return Material(
          color: const Color(0xFFF4F2FA),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Container(
                width: frameWidth,
                height: frameHeight,
                decoration: BoxDecoration(
                  color: const Color(0xFFFBFAFF),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1A373264),
                      blurRadius: 45,
                      offset: Offset(0, 18),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: _buildStep(),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStep() {
    switch (_step) {
      case 0:
        return _WelcomeScreen(onNext: () => _goToStep(1));
      case 1:
        return _PairingCodeScreen(
          codeController: _codeController,
          error: _error,
          onContinue: _continueFromCode,
          onScanQr: _scanQrCode,
          onBack: () => _goToStep(0),
        );
      case 2:
        return _ChildNameScreen(
          nameController: _nameController,
          code: _formattedCode,
          busy: _isConnecting,
          error: _error,
          onConnect: _connect,
          onBack: () {
            setState(() => _error = null);
            _goToStep(1);
          },
        );
      case 3:
        return _PermissionsScreen(
          accessibilityGranted: _accessibilityGranted,
          usageGranted: _usageGranted,
          onOpenAccessibility: _openAccessibility,
          onOpenUsage: _openUsageAccess,
          onContinue: _advanceFromPermissions,
          onSkip: () => _goToStep(4),
        );
      case 4:
        return _CompleteScreen(
          deviceName: _pairedSession?.deviceName ?? 'Your child\u2019s phone',
          ready: _accessibilityGranted,
          onComplete: widget.onComplete,
        );
      default:
        return _WelcomeScreen(onNext: () => _goToStep(1));
    }
  }
}

class _WelcomeScreen extends StatelessWidget {
  const _WelcomeScreen({required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 40, 28, 28),
      child: Column(
        children: [
          const BrandLogo(size: BrandLogoSize.hero),
          const SizedBox(height: 4),
          const Text(
            'GuardianLens',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Color(0xFF8D8A99),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Welcome!',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              color: Color(0xFF252523),
              letterSpacing: -0.05,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          const Text(
            'A little more peace of mind while your child explores, plays, and connects online.',
            style: TextStyle(
              fontSize: 14,
              color: Color(0xFF777483),
              height: 1.6,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0F373264),
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SetupIcon(
                  background: Color(0xFFE7F5EE),
                  foreground: Color(0xFF1D9E75),
                  icon: Icons.auto_awesome,
                  size: 36,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your child\u2019s safety companion',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'GuardianLens helps you look out for risky content on your child\u2019s phone without reading private conversations or saving their screen.',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFF777483),
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          const _StepDots(activeStep: 0),
          const SizedBox(height: 20),
          _PrimaryButton(label: 'Set up child\u2019s phone', onPressed: onNext),
          const SizedBox(height: 12),
          const Text(
            'Open GuardianLens on your own phone to get a one-time pairing code.',
            style: TextStyle(
              fontSize: 10,
              color: Color(0xFF8D8A99),
              height: 1.4,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _PairingCodeScreen extends StatelessWidget {
  const _PairingCodeScreen({
    required this.codeController,
    required this.error,
    required this.onContinue,
    required this.onScanQr,
    required this.onBack,
  });

  final TextEditingController codeController;
  final String? error;
  final VoidCallback onContinue;
  final VoidCallback onScanQr;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _SetupHeader(step: 1, onBack: onBack),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _BrandCaption(caption: 'GuardianLens'),
                const SizedBox(height: 4),
                const Text(
                  'Pair your child\u2019s phone',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.04,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Open GuardianLens on your own phone and show the pairing QR code, or enter the code manually below.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF777483),
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    key: const Key('setup-scan-qr'),
                    onPressed: onScanQr,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0757C9),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.qr_code_scanner, size: 20),
                    label: const Text(
                      'Scan QR Code',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Center(
                  child: Text(
                    'Point the camera at the QR code shown on your own phone. The pairing code fills in automatically.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10,
                      color: Color(0xFF8D8A99),
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const _OrDivider(),
                const SizedBox(height: 20),
                const Text(
                  'Enter code manually',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('setup-pairing-code'),
                  controller: codeController,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  enableSuggestions: false,
                  maxLength: 14,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9-]')),
                    _UpperCaseTextFormatter(),
                  ],
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'GL-XXXX-XXXX',
                    hintStyle: const TextStyle(
                      color: Color(0xFFC2BFCD),
                      fontSize: 14,
                    ),
                    prefixIcon: const Icon(
                      Icons.key_outlined,
                      size: 17,
                      color: Color(0xFF8D8A99),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 13,
                      horizontal: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFDDD9E8)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFDDD9E8)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF378ADD)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'This code is only used once to connect your child\u2019s phone.',
                  style: TextStyle(
                    fontSize: 10,
                    color: Color(0xFF8D8A99),
                    height: 1.4,
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  _SetupError(message: error!),
                ],
                const Spacer(),
                AnimatedBuilder(
                  animation: codeController,
                  builder: (context, _) {
                    final code = codeController.text
                        .replaceAll(RegExp('[^A-Za-z0-9]'), '')
                        .toUpperCase();
                    return _PrimaryButton(
                      label: 'Continue',
                      onPressed: code.length >= 8 ? onContinue : null,
                    );
                  },
                ),
                const SizedBox(height: 16),
                const _StepDots(activeStep: 1),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChildNameScreen extends StatelessWidget {
  const _ChildNameScreen({
    required this.nameController,
    required this.code,
    required this.busy,
    required this.error,
    required this.onConnect,
    required this.onBack,
  });

  final TextEditingController nameController;
  final String code;
  final bool busy;
  final String? error;
  final VoidCallback onConnect;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _SetupHeader(step: 2, onBack: onBack),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _BrandCaption(caption: 'GuardianLens'),
                const SizedBox(height: 4),
                const Text(
                  'Set Child name',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.04,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Enter the name you use for your child. It will appear in your GuardianLens app.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF777483),
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F2FC),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.key_outlined,
                        size: 16,
                        color: Color(0xFF0757C9),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Pairing code',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF777483),
                          ),
                        ),
                      ),
                      Text(
                        code,
                        key: const Key('setup-paired-code'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                          color: Color(0xFF0757C9),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Child name',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('setup-child-name'),
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 60,
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'e.g. Alex',
                    hintStyle: const TextStyle(
                      color: Color(0xFFC2BFCD),
                      fontSize: 14,
                    ),
                    prefixIcon: const Icon(
                      Icons.child_care_outlined,
                      size: 18,
                      color: Color(0xFF8D8A99),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 13,
                      horizontal: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFDDD9E8)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFDDD9E8)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF378ADD)),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Use the name you will easily recognise, like Alex or Aisha.',
                  style: TextStyle(
                    fontSize: 10,
                    color: Color(0xFF8D8A99),
                    height: 1.4,
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  _SetupError(message: error!),
                ],
                const Spacer(),
                AnimatedBuilder(
                  animation: nameController,
                  builder: (context, _) {
                    final canConnect =
                        !busy && nameController.text.trim().isNotEmpty;
                    return _PrimaryButton(
                      label: 'Connect child\u2019s phone',
                      loading: busy,
                      onPressed: canConnect ? onConnect : null,
                    );
                  },
                ),
                const SizedBox(height: 16),
                const _StepDots(activeStep: 2),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SetupError extends StatelessWidget {
  const _SetupError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.error_outline,
          size: 16,
          color: Color(0xFFC15E14),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(
              color: Color(0xFFC15E14),
              fontSize: 11,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _PermissionsScreen extends StatelessWidget {
  const _PermissionsScreen({
    required this.accessibilityGranted,
    required this.usageGranted,
    required this.onOpenAccessibility,
    required this.onOpenUsage,
    required this.onContinue,
    required this.onSkip,
  });

  final bool accessibilityGranted;
  final bool usageGranted;
  final VoidCallback onOpenAccessibility;
  final VoidCallback onOpenUsage;
  final VoidCallback onContinue;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final allGranted = accessibilityGranted && usageGranted;

    return Column(
      children: [
        const _SetupHeader(step: 3, onBack: null),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _BrandCaption(caption: 'Almost there'),
                const SizedBox(height: 4),
                const Text(
                  'A few permissions',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.04,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'GuardianLens needs these permissions to notice risky content and keep monitoring active on your child\u2019s phone.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF777483),
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 22),
                _PermissionRow(
                  icon: Icons.smartphone,
                  title: 'Screen monitoring',
                  description:
                      'Helps spot content that may not be safe for your child.',
                  status: accessibilityGranted ? 'Granted' : 'Needed',
                  statusColor: accessibilityGranted
                      ? const Color(0xFF1D9E75)
                      : const Color(0xFFC15E14),
                  statusBackground: accessibilityGranted
                      ? const Color(0xFFD7F2E5)
                      : const Color(0xFFFCE8D8),
                  onTap: onOpenAccessibility,
                ),
                const SizedBox(height: 10),
                _PermissionRow(
                  icon: Icons.schedule,
                  title: 'App limits',
                  description:
                      'Helps apply the app schedules and limits you set in GuardianLens.',
                  status: usageGranted ? 'Granted' : 'Needed',
                  statusColor: usageGranted
                      ? const Color(0xFF1D9E75)
                      : const Color(0xFFC15E14),
                  statusBackground: usageGranted
                      ? const Color(0xFFD7F2E5)
                      : const Color(0xFFFCE8D8),
                  onTap: onOpenUsage,
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F1F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.lock_outline,
                        size: 16,
                        color: Color(0xFF378ADD),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Screen images stay on this phone. They are not uploaded or shared with anyone.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF777483),
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                _PrimaryButton(
                  label: accessibilityGranted
                      ? usageGranted
                            ? 'Continue'
                            : 'Allow usage access'
                      : 'Enable screen monitoring',
                  onPressed: onContinue,
                ),
                if (!allGranted)
                  TextButton(
                    onPressed: onSkip,
                    child: const Text(
                      'Not now',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF777483),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                const _StepDots(activeStep: 3),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CompleteScreen extends StatelessWidget {
  const _CompleteScreen({
    required this.deviceName,
    required this.ready,
    required this.onComplete,
  });

  final String deviceName;
  final bool ready;
  final VoidCallback onComplete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 56, 28, 28),
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
              color: Color(0xFFE7F5EE),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check, size: 40, color: Color(0xFF1D9E75)),
          ),
          const SizedBox(height: 16),
          const BrandLogo(size: BrandLogoSize.small),
          const SizedBox(height: 10),
          const Text(
            'GuardianLens is connected',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Color(0xFF8D8A99),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "You're all set!",
            style: TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.05,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            ready
                ? 'Your child\u2019s phone is connected and GuardianLens is now quietly looking out for them.'
                : 'Your child\u2019s phone is connected. Allow monitoring in Android settings to finish protecting it.',
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF777483),
              height: 1.6,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 28),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0F373264),
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const _SetupIcon(
                      background: Color(0xFFE8F2FC),
                      foreground: Color(0xFF378ADD),
                      icon: Icons.smartphone,
                      size: 40,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            deviceName,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Linked to your GuardianLens account',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF777483),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      ready ? Icons.verified_user : Icons.link,
                      size: 19,
                      color: ready
                          ? const Color(0xFF1D9E75)
                          : const Color(0xFF378ADD),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: ready
                        ? const Color(0xFFE7F5EE)
                        : const Color(0xFFFCE8D8),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        ready ? Icons.wifi : Icons.error_outline,
                        size: 14,
                        color: ready
                            ? const Color(0xFF1D9E75)
                            : const Color(0xFFC15E14),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ready
                              ? 'Protection is active'
                              : 'Permission still needed',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: ready
                                ? const Color(0xFF1D9E75)
                                : const Color(0xFFC15E14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          const _StepDots(activeStep: 4),
          const SizedBox(height: 20),
          _PrimaryButton(label: 'Continue', onPressed: onComplete),
        ],
      ),
    );
  }
}

class _SetupHeader extends StatelessWidget {
  const _SetupHeader({required this.step, required this.onBack});

  final int step;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Row(
        children: [
          if (onBack != null)
            Material(
              color: const Color(0xFFF0EEF7),
              shape: const CircleBorder(),
              child: InkWell(
                onTap: onBack,
                customBorder: const CircleBorder(),
                child: const SizedBox(
                  width: 36,
                  height: 36,
                  child: Icon(
                    Icons.arrow_back,
                    size: 18,
                    color: Color(0xFF777483),
                  ),
                ),
              ),
            )
          else
            const SizedBox(width: 36),
          const Spacer(),
          Text(
            'Step $step of 3',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF8D8A99),
            ),
          ),
          const Spacer(),
          const SizedBox(width: 36),
        ],
      ),
    );
  }
}

class _BrandCaption extends StatelessWidget {
  const _BrandCaption({required this.caption});

  final String caption;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const BrandLogo(),
        const SizedBox(width: 8),
        Text(
          caption,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Color(0xFF8D8A99),
          ),
        ),
      ],
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.description,
    required this.status,
    required this.statusColor,
    required this.statusBackground,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final String status;
  final Color statusColor;
  final Color statusBackground;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: const Color(0xFFECEAF2)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SetupIcon(
                background: const Color(0xFFE8F2FC),
                foreground: const Color(0xFF378ADD),
                icon: icon,
                size: 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF777483),
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusBackground,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SetupIcon extends StatelessWidget {
  const _SetupIcon({
    required this.background,
    required this.foreground,
    required this.icon,
    required this.size,
  });

  final Color background;
  final Color foreground;
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(size == 36 ? 12 : 10),
      ),
      child: Icon(icon, size: 19, color: foreground),
    );
  }
}

class _StepDots extends StatelessWidget {
  const _StepDots({required this.activeStep});

  final int activeStep;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (index) {
        final active = index == activeStep;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: active ? 24 : 6,
          height: 6,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: active ? const Color(0xFF0757C9) : const Color(0xFFDDD9E8),
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF0757C9),
          disabledBackgroundColor: const Color(0xFFB8CBE5),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.chevron_right, size: 17),
                ],
              ),
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider(color: Color(0xFFECEAF2))),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'or enter manually',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Color(0xFF8D8A99),
            ),
          ),
        ),
        const Expanded(child: Divider(color: Color(0xFFECEAF2))),
      ],
    );
  }
}

/// Keeps pairing code input upper-case without fighting the cursor position.
class _UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
      composing: TextRange.empty,
    );
  }
}
