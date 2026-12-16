import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/mock_data.dart';
import '../widgets/brand_logo.dart';

class SetupFlow extends StatefulWidget {
  const SetupFlow({super.key, required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<SetupFlow> createState() => _SetupFlowState();
}

class _SetupFlowState extends State<SetupFlow> {
  int _step = 0;
  final TextEditingController _codeController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _goToStep(int step) => setState(() => _step = step);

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
        return _PairDeviceScreen(
          controller: _codeController,
          onNext: () => _goToStep(2),
          onBack: () => _goToStep(0),
        );
      case 2:
        return _PermissionsScreen(
          onNext: () => _goToStep(3),
          onBack: () => _goToStep(1),
        );
      case 3:
        return _CompleteScreen(onComplete: widget.onComplete);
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
          Text(
            'Welcome, ${child.name}!',
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              color: Color(0xFF252523),
              letterSpacing: -0.05,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          const Text(
            'A little more peace of mind while you explore, play, and connect online.',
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
                        'Your safety companion',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'GuardianLens helps your parent look out for risky content without reading your private conversations or saving your screen.',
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
          _PrimaryButton(label: 'Connect my device', onPressed: onNext),
          const SizedBox(height: 12),
          const Text(
            'Your parent will give you a one-time code to get started.',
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

class _PairDeviceScreen extends StatelessWidget {
  const _PairDeviceScreen({
    required this.controller,
    required this.onNext,
    required this.onBack,
  });

  final TextEditingController controller;
  final VoidCallback onNext;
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
                  'Connect your device',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.04,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Ask your parent to open GuardianLens and show you the pairing code.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF777483),
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 20),
                Center(
                  child: Container(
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
                    child: Container(
                      width: 142,
                      height: 142,
                      decoration: BoxDecoration(
                        color: const Color(0xFF252523),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Container(
                          width: 118,
                          height: 118,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.qr_code_2,
                            size: 92,
                            color: Color(0xFF252523),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Center(
                  child: Text(
                    'Scan the QR code with your camera',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF8D8A99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const _OrDivider(),
                const SizedBox(height: 16),
                const Text(
                  'Pairing code',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: controller,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 8,
                  inputFormatters: [
                    TextInputFormatter.withFunction((oldValue, newValue) {
                      return newValue.copyWith(
                        text: newValue.text.toUpperCase(),
                      );
                    }),
                  ],
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'e.g. GL-4829',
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
                const SizedBox(height: 4),
                const Text(
                  'This code is only used once to connect your device.',
                  style: TextStyle(
                    fontSize: 10,
                    color: Color(0xFF8D8A99),
                    height: 1.4,
                  ),
                ),
                const Spacer(),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (context, value, _) {
                    final canContinue =
                        value.text.replaceAll(RegExp(r'\s'), '').length >= 4;
                    return _PrimaryButton(
                      label: 'Connect device',
                      onPressed: canContinue ? onNext : null,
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

class _PermissionsScreen extends StatelessWidget {
  const _PermissionsScreen({required this.onNext, required this.onBack});

  final VoidCallback onNext;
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
                  'GuardianLens needs these permissions to notice risky content and keep your protection running.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF777483),
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 22),
                const _PermissionRow(
                  icon: Icons.smartphone,
                  title: 'Screen monitoring',
                  description:
                      'Helps spot content that may not be safe for you.',
                  status: 'Needed',
                  statusColor: Color(0xFFC15E14),
                  statusBackground: Color(0xFFFCE8D8),
                ),
                const SizedBox(height: 10),
                const _PermissionRow(
                  icon: Icons.wifi,
                  title: 'Device connection',
                  description: 'Keeps your parent updated that your device is protected.',
                  status: 'Ready',
                  statusColor: Color(0xFF1D9E75),
                  statusBackground: Color(0xFFD7F2E5),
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
                          'Screen images stay on this device. They are not uploaded or shared with anyone.',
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
                _PrimaryButton(label: 'Allow permissions', onPressed: onNext),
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

class _CompleteScreen extends StatelessWidget {
  const _CompleteScreen({required this.onComplete});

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
            'GuardianLens is ready',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Color(0xFF8D8A99),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "You're all set, ${child.name}!",
            style: const TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.05,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          const Text(
            'Your device is connected and GuardianLens is now quietly looking out for you.',
            style: TextStyle(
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
                            child.deviceName,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Connected to ${child.parentName}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF777483),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.verified_user,
                      size: 19,
                      color: Color(0xFF1D9E75),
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
                    color: const Color(0xFFE7F5EE),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.wifi, size: 14, color: Color(0xFF1D9E75)),
                      SizedBox(width: 8),
                      Text(
                        'Protection is active',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1D9E75),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          const _StepDots(activeStep: 3),
          const SizedBox(height: 20),
          _PrimaryButton(label: 'Go to my Home', onPressed: onComplete),
        ],
      ),
    );
  }
}

class _SetupHeader extends StatelessWidget {
  const _SetupHeader({required this.step, required this.onBack});

  final int step;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Row(
        children: [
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
          ),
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
  });

  final IconData icon;
  final String title;
  final String description;
  final String status;
  final Color statusColor;
  final Color statusBackground;

  @override
  Widget build(BuildContext context) {
    return Container(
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
      children: List.generate(4, (index) {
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
  const _PrimaryButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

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
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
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
            'or enter a code',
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
