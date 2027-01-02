import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/upi_launcher.dart';
import '../theme/app_theme.dart';
import 'ui.dart';

/// Inline Retry / Cancel footer shown on an Activity row for a Scan & pay
/// expense that was auto-recorded after opening a UPI app.
///
/// Counts down once per second and hides itself when the window ends. The
/// window length comes from [AppSettings.scanPayRetrySeconds].
class RetryCancelBar extends StatefulWidget {
  final String txId;

  /// Called when Cancel is tapped. Activity handles deletion and the Undo
  /// snackbar so its own context outlives the removed row.
  final Future<void> Function()? onCancel;

  const RetryCancelBar({super.key, required this.txId, this.onCancel});

  @override
  State<RetryCancelBar> createState() => _RetryCancelBarState();
}

class _RetryCancelBarState extends State<RetryCancelBar> {
  Timer? _timer;
  int _durationSeconds = kScanPayRetryDefaultSeconds;
  int _elapsed = 0;
  bool _retrying = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncFromState();
  }

  void _syncFromState() {
    final state = Provider.of<AppState>(context);
    _durationSeconds = state.settings.scanPayRetrySeconds;
    final attempt = state.upiAttemptFor(widget.txId);
    if (attempt == null) {
      _elapsed = _durationSeconds;
      _stopTimer();
      return;
    }
    final remaining = (state.upiAttemptRemaining(attempt).inMilliseconds / 1000).ceil();
    _elapsed = (_durationSeconds - remaining).clamp(0, _durationSeconds);
    if (_elapsed < _durationSeconds) {
      _startTimer();
    } else {
      _stopTimer();
    }
  }

  void _startTimer() {
    if (_timer?.isActive ?? false) return;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _tick() {
    if (!mounted) return;
    setState(() => _elapsed++);
    if (_elapsed >= _durationSeconds) _stopTimer();
  }

  @override
  void dispose() {
    _stopTimer();
    super.dispose();
  }

  Future<void> _retry() async {
    if (_retrying) return;
    Haptics.tap();
    setState(() => _retrying = true);
    final state = context.read<AppState>();
    UpiLaunchOutcome outcome;
    try {
      outcome = await state.retryUpiAttempt(widget.txId);
    } catch (_) {
      outcome = UpiLaunchOutcome.failed;
    }
    if (!mounted) return;
    setState(() {
      _retrying = false;
      if (outcome == UpiLaunchOutcome.started) {
        _durationSeconds = state.settings.scanPayRetrySeconds;
        _elapsed = 0;
      }
    });
    if (outcome == UpiLaunchOutcome.started) {
      _startTimer();
      Haptics.success();
    } else {
      Haptics.error();
      showMoneeSnack(context, upiLaunchErrorMessage(outcome), error: true);
    }
  }

  Future<void> _cancel() async {
    if (_retrying) return;
    Haptics.tap();
    _stopTimer();
    final onCancel = widget.onCancel;
    if (onCancel != null) {
      await onCancel();
      return;
    }
    await context.read<AppState>().cancelUpiAttempt(widget.txId);
  }

  String _countdown(int seconds) {
    final minutes = seconds ~/ 60;
    final rest = seconds % 60;
    return '$minutes:${rest.toString().padLeft(2, '0')} left';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (state.upiAttemptFor(widget.txId) == null) return const SizedBox.shrink();
    final remaining = (_durationSeconds - _elapsed).clamp(0, _durationSeconds);
    if (remaining <= 0) return const SizedBox.shrink();

    final retryColor = context.colors.primary;
    final cancelColor = context.colors.error;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(height: 1, color: context.colors.outline.withValues(alpha: 0.16)),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.timer_outlined, size: 15, color: context.colors.onSurfaceVariant),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  _countdown(remaining),
                  key: Key('upi-countdown-${widget.txId}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.texts.labelSmall?.copyWith(
                    color: context.colors.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              _AttemptAction(
                key: Key('upi-retry-${widget.txId}'),
                label: _retrying ? 'Opening…' : 'Retry',
                icon: _retrying ? null : Icons.refresh_rounded,
                color: retryColor,
                onTap: _retrying ? null : _retry,
              ),
              const SizedBox(width: 8),
              _AttemptAction(
                key: Key('upi-cancel-${widget.txId}'),
                label: 'Cancel',
                icon: Icons.close_rounded,
                color: cancelColor,
                onTap: _retrying ? null : _cancel,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AttemptAction extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color color;
  final VoidCallback? onTap;

  const _AttemptAction({
    super.key,
    required this.label,
    this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final fg = enabled ? color : color.withValues(alpha: 0.45);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: color.withValues(alpha: enabled ? 0.13 : 0.07),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: color.withValues(alpha: enabled ? 0.28 : 0.14)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: fg),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: context.texts.labelMedium?.copyWith(color: fg, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
