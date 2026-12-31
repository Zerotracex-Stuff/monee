import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';

/// An action requested from outside the app: a launcher shortcut, the home
/// screen widget, or a bank message shared into Monee.
class QuickAction {
  /// 'add' for a blank new transaction, or 'shared' with [text].
  final String type;
  final String? text;

  const QuickAction(this.type, {this.text});
}

/// Bridges native quick-capture entry points (share sheet, launcher shortcuts,
/// home-screen widget) into Flutter and keeps the widget summary up to date.
class QuickActions {
  QuickActions._();
  static final QuickActions instance = QuickActions._();
  static const MethodChannel _channel = MethodChannel('monee/quick');

  Future<void> Function(QuickAction action)? _handler;
  final List<QuickAction> _queue = [];
  bool _bound = false;
  bool _consuming = false;
  String? _lastWidgetPayload;

  bool get _supported => !kIsWeb && Platform.isAndroid;

  void bind(Future<void> Function(QuickAction action) handler) {
    _handler = handler;
    if (!_bound && _supported) {
      _bound = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'pendingChanged') {
          await consumePending();
        }
        return null;
      });
    }
    if (_queue.isNotEmpty) {
      final queued = List<QuickAction>.from(_queue);
      _queue.clear();
      for (final action in queued) {
        _deliver(action);
      }
    }
    if (_supported) consumePending();
  }

  void unbind(Future<void> Function(QuickAction action) handler) {
    if (identical(_handler, handler)) _handler = null;
  }

  void _deliver(QuickAction action) {
    final handler = _handler;
    if (handler == null) {
      _queue.add(action);
      return;
    }
    handler(action);
  }

  /// Pulls any quick action Android is holding for us. Native clears it on
  /// read, so calling this on every resume never fires an action twice.
  Future<void> consumePending() async {
    if (!_supported || _consuming) return;
    _consuming = true;
    try {
      final result = await _channel.invokeMethod<dynamic>('getPendingAction');
      if (result is Map) {
        final map = Map<String, dynamic>.from(result);
        final type = map['type'] as String?;
        if (type != null && type.isNotEmpty) {
          _deliver(QuickAction(type, text: map['text'] as String?));
        }
      }
    } catch (_) {
      // No native side (tests / unsupported platforms).
    } finally {
      _consuming = false;
    }
  }

  /// Pushes the balance summary to the Android home-screen widget.
  Future<void> updateWidget(AppState state) async {
    if (!_supported || !state.initialized) return;
    try {
      final hide = state.settings.hideAmounts || !state.settings.onboardingDone;
      final balance = hide ? '••••' : state.money(state.homeTotalBalanceBase);
      final subtitle = !state.settings.onboardingDone
          ? 'Tap to open Monee'
          : state.hasActiveBudgets
              ? (state.settings.hideAmounts
                  ? 'Tap to add a transaction'
                  : 'Safe to spend ${state.money(state.safeToSpendToday)} / day')
              : 'Tap to add a transaction';
      final payload = '$balance|$subtitle';
      if (payload == _lastWidgetPayload) return;
      _lastWidgetPayload = payload;
      await _channel.invokeMethod('updateWidget', {
        'label': 'Total balance',
        'balance': balance,
        'subtitle': subtitle,
      });
    } catch (_) {
      // Widget updates are best-effort.
    }
  }
}
