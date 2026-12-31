import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/security_service.dart';
import '../theme/ambient_background.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> with SingleTickerProviderStateMixin {
  String _pin = '';
  bool _error = false;
  bool _checking = false;
  late final AnimationController _shakeController;
  late final Animation<double> _shake;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
    _shake = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0, end: -12), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -12, end: 12), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 12, end: -9), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -9, end: 7), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 7, end: 0), weight: 1),
    ]).animate(CurvedAnimation(parent: _shakeController, curve: Curves.easeOut));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tryBiometric();
    });
  }

  Future<void> _tryBiometric() async {
    if (_checking || !mounted) return;
    final state = context.read<AppState>();
    if (!state.settings.biometricEnabled) return;
    setState(() => _checking = true);
    final ok = await SecurityService.instance.authenticate(
      title: 'Unlock Monee',
      subtitle: 'Confirm your fingerprint or face',
    );
    if (!mounted) return;
    if (ok) {
      await state.unlockApp();
      return;
    }
    setState(() => _checking = false);
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  Future<void> _onDigit(String digit) async {
    if (_checking || _pin.length >= 4) return;
    Haptics.light();
    setState(() {
      _pin += digit;
      _error = false;
    });
    if (_pin.length == 4) {
      setState(() => _checking = true);
      final ok = await context.read<AppState>().verifyPin(_pin);
      if (!mounted) return;
      if (!ok) {
        _shakeController.forward(from: 0);
        Haptics.error();
        setState(() {
          _checking = false;
          _error = true;
          _pin = '';
        });
      }
    }
  }

  void _backspace() {
    if (_checking || _pin.isEmpty) return;
    Haptics.tap();
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final name = state.settings.name.trim();
    return AmbientBackground(
      child: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            const MoneeLogo(size: 64),
            const SizedBox(height: 20),
            Text(
              name.isEmpty ? 'Welcome back' : 'Welcome back, $name',
              style: context.texts.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              _error
                  ? 'That PIN was not right. Try again.'
                  : state.settings.biometricEnabled
                      ? 'Use biometrics or enter your 4-digit PIN'
                      : 'Enter your 4-digit PIN to unlock Monee',
              textAlign: TextAlign.center,
              style: context.texts.bodyMedium?.copyWith(
                color: _error ? MoneeColors.coral : context.colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 28),
            AnimatedBuilder(
              animation: _shake,
              builder: (context, child) => Transform.translate(offset: Offset(_shake.value, 0), child: child),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 4; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      margin: const EdgeInsets.symmetric(horizontal: 9),
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < _pin.length
                            ? (_error ? MoneeColors.coral : context.colors.primary)
                            : Colors.transparent,
                        border: Border.all(
                          color: i < _pin.length
                              ? (_error ? MoneeColors.coral : context.colors.primary)
                              : context.colors.onSurfaceVariant.withValues(alpha: 0.5),
                          width: 1.8,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 36),
            _Keypad(
              onDigit: _onDigit,
              onBackspace: _backspace,
              enabled: !_checking,
              biometricEnabled: state.settings.biometricEnabled,
              onBiometric: _tryBiometric,
            ),
            const Spacer(flex: 2),
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_rounded, size: 13, color: context.colors.onSurfaceVariant.withValues(alpha: 0.7)),
                  const SizedBox(width: 6),
                  Text(
                    'Your data stays on this device',
                    style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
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

class _Keypad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final bool enabled;
  final bool biometricEnabled;
  final VoidCallback? onBiometric;

  const _Keypad({
    required this.onDigit,
    required this.onBackspace,
    required this.enabled,
    this.biometricEnabled = false,
    this.onBiometric,
  });

  @override
  Widget build(BuildContext context) {
    Widget key(String label) {
      return SizedBox(
        width: 74,
        height: 68,
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: enabled ? () => onDigit(label) : null,
            child: Center(
              child: Text(
                label,
                style: context.texts.headlineMedium?.copyWith(
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w600,
                  fontSize: 26,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [key('1'), const SizedBox(width: 24), key('2'), const SizedBox(width: 24), key('3')],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [key('4'), const SizedBox(width: 24), key('5'), const SizedBox(width: 24), key('6')],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [key('7'), const SizedBox(width: 24), key('8'), const SizedBox(width: 24), key('9')],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 74,
              height: 68,
              child: biometricEnabled
                  ? IconButton(
                      onPressed: enabled ? onBiometric : null,
                      tooltip: 'Unlock with biometrics',
                      icon: Icon(Icons.fingerprint_rounded, size: 30, color: context.colors.primary),
                    )
                  : null,
            ),
            const SizedBox(width: 24),
            key('0'),
            const SizedBox(width: 24),
            SizedBox(
              width: 74,
              height: 68,
              child: IconButton(
                onPressed: enabled ? onBackspace : null,
                icon: Icon(Icons.backspace_outlined, color: context.colors.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
