import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../config/api_config.dart';
import '../config/moderation_config.dart';
import '../models/monitoring_rule.dart';
import '../services/api_client.dart';
import '../services/app_control_gate.dart';
import '../services/device_session.dart';
import '../services/event_queue.dart';
import '../services/moderator.dart';
import '../services/monitor_controller.dart';
import '../services/rule_cache.dart';
import '../theme.dart';
import '../widgets/child_screen_header.dart';
import '../widgets/warning_overlay.dart';

/// Status + control screen for the on-device moderator.
///
/// Loads the bundled model, syncs the parent's monitoring rule, then samples
/// the screen on a timer, classifies each new frame locally, warns the child
/// and reports flagged frames to the GuardianLens backend.
class ModerationScreen extends StatefulWidget {
  const ModerationScreen({
    super.key,
    required this.api,
    required this.session,
    required this.onUnpaired,
  });

  final ChildApiClient api;
  final DeviceSession session;

  /// Called after a revoked credential has been cleared from this device.
  final VoidCallback onUnpaired;

  @override
  State<ModerationScreen> createState() => _ModerationScreenState();
}

class _ModerationScreenState extends State<ModerationScreen> {
  static const _uuid = Uuid();

  ModeratorClassifier? _classifier;
  MonitorController? _controller;
  Timer? _ruleTimer;
  Timer? _retryTimer;
  Timer? _controlTimer;

  final EventQueue _eventQueue = EventQueue();
  final RuleCache _ruleCache = RuleCache();
  final AppControlGate _appControlGate = AppControlGate();
  bool _flushingEvents = false;
  bool _enforcingControls = false;
  int _pendingEvents = 0;

  /// Last time sampled screen time was counted against the app controls.
  DateTime? _lastControlTick;
  bool _controlBlocked = false;
  String? _controlNote;

  MonitoringRule? _rule;
  bool _syncingRule = false;
  bool _usingCachedRule = false;
  String? _ruleError;

  String? _error;
  bool _monitoring = false;
  bool _accessibilityEnabled = false;
  bool _userStopped = false;
  ModerationResult? _lastResult;
  Uint8List? _lastFrame;
  int _warnings = 0;
  int _reported = 0;
  String? _reportNote;
  bool _reportFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ruleTimer?.cancel();
    _retryTimer?.cancel();
    _controlTimer?.cancel();
    _controller?.stop();
    _classifier?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final classifier = await ModeratorClassifier.load();
      final controller = MonitorController(classifier: classifier)
        ..onResult = _handleResult
        ..onWarning = _handleWarning
        ..onError = _handleError;
      if (!mounted) {
        classifier.dispose();
        return;
      }
      setState(() {
        _classifier = classifier;
        _controller = controller;
      });
      await _refreshNativeStatus();
      if (!mounted) return;
      await _syncRule(controller);
      if (!mounted) return;
      // Parent changes should reach the child without a restart.
      _ruleTimer ??= Timer.periodic(
        const Duration(seconds: 60),
        (_) => _syncRule(),
      );
      // Queued reports are retried independently of rule polling so a brief
      // outage does not delay the next rule check.
      _retryTimer ??= Timer.periodic(
        const Duration(seconds: 20),
        (_) => _flushEvents(),
      );
      // Schedules and daily limits are checked even while protection is
      // stopped so a new window is picked up without waiting for a rule poll.
      _controlTimer ??= Timer.periodic(
        const Duration(seconds: 15),
        (_) => _enforceAppControls(),
      );
      unawaited(_flushEvents());
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = '$error');
    }
  }

  /// Fetches the parent's rule, applies it, then acknowledges the version.
  /// When the server is unreachable, the last saved rule keeps protection
  /// running with a clear offline message.
  Future<void> _syncRule([MonitorController? controller]) async {
    final target = controller ?? _controller;
    if (target == null || _syncingRule) return;

    setState(() {
      _syncingRule = true;
      _ruleError = null;
    });

    try {
      final rule = await widget.api.fetchRule();
      await _ruleCache.save(rule.toJson());
      if (!mounted) return;
      await _applyRule(rule, target);
      if (!mounted) return;
      setState(() {
        _rule = rule;
        _syncingRule = false;
        _usingCachedRule = false;
      });
      await _enforceAppControls();
      if (!mounted) return;

      if (rule.needsAcknowledgement) {
        try {
          final acknowledged = await widget.api.acknowledgeRule(rule.version);
          await _ruleCache.save(acknowledged.toJson());
          if (!mounted) return;
          setState(() => _rule = acknowledged);
        } on ApiException catch (error) {
          if (!mounted) return;
          setState(() {
            _ruleError =
                'Settings applied, but not confirmed: ${error.message}';
          });
        }
      }
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        if (!mounted) return;
        setState(() {
          _syncingRule = false;
          _ruleError = error.message;
        });
        await _handleUnpaired();
        return;
      }
      final cached = await _readCachedRule();
      if (!mounted) return;
      if (cached != null) {
        await _applyRule(cached, target);
        if (!mounted) return;
        setState(() {
          _rule = cached;
          _syncingRule = false;
          _usingCachedRule = true;
          _ruleError = 'Offline — using the last saved settings.';
        });
        await _enforceAppControls();
        if (!mounted) return;
      } else {
        setState(() {
          _syncingRule = false;
          _ruleError = error.message;
        });
      }
    } catch (_) {
      final cached = await _readCachedRule();
      if (!mounted) return;
      if (cached != null) {
        await _applyRule(cached, target);
        if (!mounted) return;
        setState(() {
          _rule = cached;
          _syncingRule = false;
          _usingCachedRule = true;
          _ruleError = 'Offline — using the last saved settings.';
        });
        await _enforceAppControls();
        if (!mounted) return;
      } else {
        setState(() {
          _syncingRule = false;
          _ruleError = 'Could not load the monitoring settings.';
        });
      }
    }
  }

  Future<MonitoringRule?> _readCachedRule() async {
    try {
      final cached = await _ruleCache.load();
      if (cached == null) return null;
      return MonitoringRule.fromJson(cached.payload);
    } catch (_) {
      return null;
    }
  }

  Future<void> _applyRule(MonitoringRule rule, MonitorController target) async {
    target
      ..threshold = rule.threshold
      ..sampleInterval = rule.sampleInterval;

    // A parent can pause monitoring for the whole family. Stop the sampler
    // immediately when this device receives the paused rule (including on
    // the 60-second poll or when replaying a cached rule).
    if (rule.isPaused && target.isRunning) {
      await target.stop();
      if (!mounted) return;
      setState(() => _monitoring = false);
      _lastControlTick = null;
    }
    await _configureNative(rule);
  }

  /// Gives the native service everything it needs to keep working after this
  /// Flutter screen is closed. No screenshot or text is ever handed to it.
  Future<void> _configureNative(MonitoringRule rule) async {
    await _controller?.screenCapture.configureMonitor(
      baseUrl: ApiConfig.baseUrl,
      credential: widget.session.credential,
      ruleJson: jsonEncode(rule.toJson()),
      enabled: !_userStopped,
    );
  }

  Future<void> _refreshNativeStatus() async {
    final capture = _controller?.screenCapture;
    if (capture == null) return;
    final enabled = await capture.isAccessibilityEnabled();
    final monitorEnabled = await capture.isMonitorEnabled();
    final running = await capture.isNativeMonitorRunning();
    if (!mounted) return;
    setState(() {
      _accessibilityEnabled = enabled;
      _userStopped = !monitorEnabled;
      _monitoring = running;
    });
  }

  /// Android can identify the foreground app when Usage access was granted.
  /// Desktop previews and denied permission simply fall back to conservative
  /// accounting in [AppControlGate].
  Future<String?> _foregroundPackage() async {
    final controller = _controller;
    if (controller == null) return null;
    try {
      return await controller.foregroundPackage();
    } catch (_) {
      return null;
    }
  }

  /// Counts sampled time since the previous check against the current rule.
  Future<void> _recordControlTime({String? package, DateTime? now}) async {
    final rule = _rule;
    final previous = _lastControlTick;
    final current = now ?? DateTime.now();
    if (rule == null || !_monitoring || previous == null) {
      _lastControlTick = current;
      return;
    }
    final elapsed = current.difference(previous);
    if (elapsed.inSeconds > 0) {
      await _appControlGate.record(
        rule,
        elapsed,
        package: package,
        now: current,
      );
    }
    _lastControlTick = current;
  }

  /// Re-checks the parent's app windows and daily limits, stopping protection
  /// when the current time or usage budget is outside them.
  Future<void> _enforceAppControls() async {
    if (_enforcingControls) return;
    _enforcingControls = true;
    try {
      final rule = _rule;
      if (rule == null) return;
      final now = DateTime.now();
      final package = await _foregroundPackage();
      if (!mounted) return;

      await _recordControlTime(package: package, now: now);
      if (!mounted) return;

      final decision = await _appControlGate.check(
        rule,
        package: package,
        now: now,
      );
      if (!mounted) return;
      setState(() {
        _controlBlocked = !decision.allowed;
        _controlNote = decision.allowed ? null : decision.reason;
      });

      if (!decision.allowed && _monitoring) {
        await _controller?.stop();
        if (!mounted) return;
        setState(() => _monitoring = false);
        _lastControlTick = null;
      }
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _controlNote =
            'Could not check your app schedule. Using the last saved settings.',
      );
    } finally {
      _enforcingControls = false;
    }
  }

  /// Replays persisted events. Failures stay queued with a short backoff.
  Future<QueueFlushResult?> _flushEvents() async {
    final queue = _eventQueue;
    if (_flushingEvents) return null;
    _flushingEvents = true;
    try {
      final result = await queue.flush(
        upload: widget.api.submitEventBody,
        stopOnError: (error) => error is ApiException && error.isUnauthorized,
      );
      if (result.stopped) await _handleUnpaired();
      if (!mounted) return result;
      setState(() {
        _pendingEvents = result.remaining;
        if (result.sent > 0) {
          _reported += result.sent;
          _reportFailed = false;
          _reportNote = result.remaining > 0
              ? '${result.remaining} report(s) still waiting to sync.'
              : 'Last report sent to your parent.';
        } else if (result.failed > 0 || result.remaining > 0) {
          _reportFailed = true;
          _reportNote = result.remaining > 0
              ? '${result.remaining} report(s) saved on this device. '
                    'We’ll send them automatically.'
              : null;
        }
      });
      return result;
    } catch (_) {
      var pending = _pendingEvents;
      try {
        pending = await queue.pendingCount();
      } catch (_) {
        // Keep the last known count if storage itself is unavailable.
      }
      if (!mounted) return null;
      setState(() {
        _pendingEvents = pending;
        _reportFailed = true;
        _reportNote =
            'Reports are saved on this device until the connection '
            'is available again.';
      });
      return null;
    } finally {
      _flushingEvents = false;
    }
  }

  Future<void> _handleUnpaired() async {
    // Never leave queued events, app usage or a stale rule behind for another
    // child who pairs this device later.
    _controlTimer?.cancel();
    await _eventQueue.clear();
    await _ruleCache.clear();
    await _appControlGate.clear();
    await widget.session.clear();
    widget.api.credential = null;
    await _controller?.screenCapture.clearMonitorData();
    await _controller?.stop();
    if (!mounted) return;
    setState(() {
      _lastControlTick = null;
      _controlBlocked = false;
      _controlNote = null;
    });
    widget.onUnpaired();
  }

  void _handleResult(ModerationResult result, Uint8List frame) {
    if (!mounted) return;
    setState(() {
      _lastResult = result;
      _lastFrame = frame;
    });
  }

  void _handleWarning(ModerationResult result) {
    if (!mounted) return;
    setState(() => _warnings++);
    unawaited(_report(result));
    showWarningOverlay(context);
  }

  /// Persists one flagged frame first, then tries to send it. If the device is
  /// offline the queued event is retried automatically by [_flushEvents].
  Future<void> _report(ModerationResult result) async {
    try {
      await _eventQueue.enqueue(<String, dynamic>{
        'event_id': _uuid.v4(),
        'occurred_at': DateTime.now().toUtc().toIso8601String(),
        'category': 'sexual',
        'risk_level': _riskLevel(result.unsafeProbability),
        'probability': result.unsafeProbability,
        'threshold': _controller?.threshold ?? ModerationConfig.unsafeThreshold,
        'decision_reason': 'visual',
        'warning_shown': true,
        'details': <String, dynamic>{
          'model': 'moderator_int8',
          'label': result.label,
          'inference_ms': result.elapsed.inMilliseconds,
          'device': widget.session.deviceName,
        },
      });
      await _flushEvents();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _reportFailed = true;
        _reportNote = 'Could not save the report on this device.';
      });
    }
  }

  static String _riskLevel(double probability) {
    if (probability >= 0.85) return 'high';
    if (probability >= 0.60) return 'medium';
    return 'low';
  }

  void _handleError(Object error) {
    if (!mounted) return;
    setState(() => _error = '$error');
  }

  Future<void> _toggleMonitoring() async {
    final controller = _controller;
    if (controller == null) return;
    if (_rule?.isPaused == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your parent has paused monitoring.')),
      );
      return;
    }

    final capture = controller.screenCapture;
    if (_monitoring) {
      await _recordControlTime(package: await _foregroundPackage());
      _userStopped = true;
      await capture.setMonitorEnabled(false);
      if (!mounted) return;
      setState(() => _monitoring = false);
      _lastControlTick = null;
      return;
    }

    if (_controlBlocked || (_rule != null && _rule!.appControls.isNotEmpty)) {
      // A window can close between timer ticks; always re-check before start.
      await _enforceAppControls();
      if (!mounted) return;
      if (_controlBlocked) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_controlNote ?? 'Your parent set an app schedule.'),
          ),
        );
        return;
      }
    }

    if (!_accessibilityEnabled) {
      await capture.openAccessibilitySettings();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Turn on GuardianLens protection here. It will keep checking '
            'selected apps even after you leave this app.',
          ),
        ),
      );
      return;
    }

    _userStopped = false;
    final rule = _rule ?? MonitoringRule.defaults;
    await _configureNative(rule);
    await capture.setMonitorEnabled(true);
    await _refreshNativeStatus();
    if (!mounted) return;
    _lastControlTick = DateTime.now();
    if (!_monitoring) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Protection will start when Android reconnects the service.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _classifier != null;
    final rule = _rule;
    final paused = rule?.isPaused ?? false;
    final colors = context.colors;

    return Scaffold(
      backgroundColor: colors.pageBackground,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          children: [
            const ChildScreenHeader(title: 'Protection'),
            const SizedBox(height: 24),
            _StatusSummaryCard(
              ready: ready,
              monitoring: _monitoring,
              paused: paused,
              error: _error,
              labels: _classifier?.labels ?? const [],
              session: widget.session,
              rule: rule,
              syncing: _syncingRule,
              ruleError: _ruleError,
              pendingEvents: _pendingEvents,
              usingCachedRule: _usingCachedRule,
              onRefresh: _syncingRule ? null : () => _syncRule(),
              onRetry: () {
                if (!_syncingRule) unawaited(_syncRule());
                unawaited(_flushEvents());
              },
            ),
            const SizedBox(height: 16),
            _ConfigCard(
              threshold:
                  _controller?.threshold ?? ModerationConfig.unsafeThreshold,
              interval:
                  _controller?.sampleInterval ??
                  ModerationConfig.sampleInterval,
              sensitivity: rule?.sensitivityLabel,
            ),
            if (rule != null && rule.appControls.isNotEmpty) ...[
              const SizedBox(height: 12),
              _AppControlsCard(
                explanations: rule.controlExplanations,
                status: _controlNote,
                blocked: _controlBlocked,
                onUsageAccess: () => unawaited(_controller?.openUsageAccess()),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: ready && !paused && !_controlBlocked
                  ? _toggleMonitoring
                  : null,
              icon: Icon(
                paused || _controlBlocked
                    ? Icons.pause_circle_outline
                    : _monitoring
                    ? Icons.stop
                    : Icons.play_arrow,
              ),
              label: Text(
                paused
                    ? 'Paused by parent'
                    : _controlBlocked
                    ? 'Paused by schedule'
                    : _monitoring
                    ? 'Stop protection'
                    : _accessibilityEnabled
                    ? 'Start protection'
                    : 'Enable background protection',
              ),
            ),
            if (!_accessibilityEnabled && !paused) ...[
              const SizedBox(height: 10),
              Text(
                'One-time setup: allow GuardianLens in Android Accessibility '
                'settings so protection continues outside this app.',
                style: TextStyle(fontSize: 12, color: colors.textSecondary),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => showWarningOverlay(context),
              icon: const Icon(Icons.warning_amber_rounded),
              label: const Text('Preview warning'),
            ),
            if (_lastFrame != null) ...[
              const SizedBox(height: 20),
              const Text(
                'Last sampled frame',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  _lastFrame!,
                  height: 180,
                  fit: BoxFit.contain,
                ),
              ),
            ],
            const SizedBox(height: 20),
            if (_lastResult != null) _ResultCard(result: _lastResult!),
            if (_warnings > 0) ...[
              const SizedBox(height: 8),
              Text(
                'Warnings shown: $_warnings',
                style: TextStyle(color: AppColors.dangerRedLight),
              ),
            ],
            if (_reported > 0) ...[
              const SizedBox(height: 4),
              Text(
                'Reports sent: $_reported',
                style: TextStyle(color: AppColors.successGreen),
              ),
            ],
            if (_reportNote != null) ...[
              const SizedBox(height: 6),
              Text(
                _reportNote!,
                style: TextStyle(
                  fontSize: 12,
                  color: _reportFailed
                      ? AppColors.warningOrange
                      : AppColors.successGreen,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shared panel styling so child screens use the same cards as the parent app.
class _Panel extends StatelessWidget {
  const _Panel({
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tinted = color != null;

    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? colors.cardBackground,
        borderRadius: BorderRadius.circular(20),
        boxShadow: tinted ? null : const [AppShadows.form],
      ),
      child: child,
    );
  }
}

class _StatusSummaryCard extends StatelessWidget {
  const _StatusSummaryCard({
    required this.ready,
    required this.monitoring,
    required this.paused,
    required this.error,
    required this.labels,
    required this.session,
    required this.rule,
    required this.syncing,
    required this.ruleError,
    required this.pendingEvents,
    required this.usingCachedRule,
    required this.onRefresh,
    required this.onRetry,
  });

  final bool ready;
  final bool monitoring;
  final bool paused;
  final String? error;
  final List<String> labels;
  final DeviceSession session;
  final MonitoringRule? rule;
  final bool syncing;
  final String? ruleError;
  final int pendingEvents;
  final bool usingCachedRule;
  final VoidCallback? onRefresh;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final rule = this.rule;
    final synced = rule != null && !rule.needsAcknowledgement;

    final IconData statusIcon;
    final Color statusColor;
    final String statusTitle;
    final String statusSubtitle;
    if (error != null) {
      statusIcon = Icons.error_outline;
      statusColor = AppColors.dangerRed;
      statusTitle = 'Something went wrong';
      statusSubtitle = error!;
    } else if (paused) {
      statusIcon = Icons.pause_circle_outline;
      statusColor = AppColors.warningOrange;
      statusTitle = 'Paused by parent';
      statusSubtitle = 'Monitoring is paused for this device';
    } else if (monitoring) {
      statusIcon = Icons.shield;
      statusColor = AppColors.successGreen;
      statusTitle = 'Protection active';
      statusSubtitle = 'Sampling the screen regularly';
    } else if (ready) {
      statusIcon = Icons.verified_user_outlined;
      statusColor = AppColors.primaryBlue;
      statusTitle = 'Ready';
      statusSubtitle = 'Classes: ${labels.join(", ")}';
    } else {
      statusIcon = Icons.hourglass_top;
      statusColor = AppColors.warningOrange;
      statusTitle = 'Starting up';
      statusSubtitle = 'Loading the on-device model...';
    }

    final connectionText = rule == null
        ? 'Fetching your parent\'s settings...'
        : usingCachedRule
        ? 'Rule v${rule.version} saved on this device'
        : 'Rule v${rule.version} ${synced ? 'synced' : 'pending'}';
    final metaParts = <String>[
      if (rule != null) 'Sensitivity: ${rule.sensitivityLabel}',
      if (rule != null) 'Sampling every ${rule.sampleInterval.inSeconds}s',
      if (rule != null && rule.monitoredPackages.isNotEmpty)
        '${rule.monitoredPackages.length} apps',
      if (pendingEvents > 0) '$pendingEvents queued',
    ];
    final hasOfflineCallout = ruleError != null || pendingEvents > 0;
    final pendingLabel =
        '$pendingEvents report${pendingEvents == 1 ? '' : 's'} waiting to sync.';
    final calloutMessage = ruleError == null
        ? pendingLabel
        : pendingEvents > 0
        ? '$ruleError $pendingLabel'
        : ruleError!;

    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(statusIcon, size: 22, color: statusColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      statusTitle,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      statusSubtitle,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.4,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: colors.borderSubtle),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.phonelink_lock_outlined,
                size: 16,
                color: AppColors.primaryBlue,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  session.deviceName,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton(
                onPressed: onRefresh,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: syncing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Sync',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                synced
                    ? Icons.check_circle_outline
                    : Icons.sync_problem_outlined,
                size: 14,
                color: synced
                    ? AppColors.successGreen
                    : AppColors.warningOrange,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  connectionText,
                  style: TextStyle(
                    fontSize: 11,
                    color: synced
                        ? AppColors.successGreen
                        : AppColors.warningOrange,
                  ),
                ),
              ),
            ],
          ),
          if (metaParts.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              metaParts.join(' ? '),
              style: TextStyle(
                fontSize: 11,
                height: 1.4,
                color: colors.textSecondary,
              ),
            ),
          ],
          if (hasOfflineCallout) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.softAmberBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.calloutBorder),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.cloud_off_outlined,
                    size: 16,
                    color: AppColors.warningOrange,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      calloutMessage,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.4,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onRetry,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Retry',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AppControlsCard extends StatelessWidget {
  const _AppControlsCard({
    required this.explanations,
    required this.status,
    required this.blocked,
    required this.onUsageAccess,
  });

  final List<String> explanations;
  final String? status;
  final bool blocked;
  final VoidCallback onUsageAccess;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return _Panel(
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'App schedule & limits',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            if (explanations.isEmpty)
              const Text(
                'No per-app schedule or daily limit is set.',
                style: TextStyle(fontSize: 12),
              )
            else
              for (final explanation in explanations)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.schedule,
                        size: 14,
                        color: AppColors.primaryBlue,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          explanation,
                          style: const TextStyle(fontSize: 12, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
            if (status != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: blocked ? colors.softAmberBg : colors.softGreenSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.borderSubtle),
                ),
                child: Text(
                  status!,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onUsageAccess,
                icon: const Icon(Icons.tune_outlined, size: 15),
                label: const Text('Allow usage access for exact app limits'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfigCard extends StatelessWidget {
  const _ConfigCard({
    required this.threshold,
    required this.interval,
    this.sensitivity,
  });

  final double threshold;
  final Duration interval;
  final String? sensitivity;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return _Panel(
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Configuration',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Input size: '
              '${ModerationConfig.imageSize}×${ModerationConfig.imageSize}',
            ),
            Text('Sensitivity: ${sensitivity ?? "Balanced"}'),
            Text('Threshold: ${threshold.toStringAsFixed(2)}'),
            Text('Sample interval: ${interval.inSeconds}s'),
          ],
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result});

  final ModerationResult result;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return _Panel(
      padding: EdgeInsets.zero,
      color: result.isUnsafe ? colors.paleRedSurface : colors.paleGreenSurface,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Last result: ${result.label}',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text('P(unsafe) = ${result.unsafeProbability.toStringAsFixed(3)}'),
            Text('Inference: ${result.elapsed.inMilliseconds} ms'),
          ],
        ),
      ),
    );
  }
}
