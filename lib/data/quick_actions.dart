import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';

/// An action requested from outside the app: a launcher shortcut, a
/// home-screen widget, or a bank message shared into Monee.
class QuickAction {
  /// 'add' for a blank new transaction, 'scan_pay' for the UPI QR scanner, or
  /// 'shared' with [text].
  final String type;
  final String? text;

  const QuickAction(this.type, {this.text});
}

/// Builds the summary pushed to the native home-screen widgets: the balance
/// widget, the Scan & pay shortcut widget and the accounts balance widget.
///
/// Hidden savings are left out entirely and every amount is masked when
/// Hide amounts is on or onboarding is not finished yet.
Map<String, Object> buildWidgetPayload(AppState state) {
  final ready = state.settings.onboardingDone;
  final hideAmounts = state.settings.hideAmounts;
  final hide = hideAmounts || !ready;
  final balance = hide ? '••••' : state.money(state.homeTotalBalanceBase);
  final subtitle = !ready
      ? 'Tap to open Monee'
      : state.hasActiveBudgets
          ? (hideAmounts
              ? 'Tap to add a transaction'
              : 'Safe to spend ${state.money(state.safeToSpendToday)} / day')
          : 'Tap to add a transaction';
  final accounts = ready
      ? state.scanPayAccounts.take(4).map((account) {
          final amount = state.accountBalance(account.id);
          return <String, Object>{
            'name': account.name,
            'balance': hideAmounts
                ? '••••'
                : state.money(amount, currency: account.currency),
            'color': account.color,
          };
        }).toList(growable: false)
      : const <Map<String, Object>>[];
  return {
    'label': 'Total balance',
    'balance': balance,
    'subtitle': subtitle,
    'scanPayEnabled': state.settings.scanPayEnabled,
    'accounts': jsonEncode(accounts),
  };
}

/// Bridges native quick-capture entry points (share sheet, launcher shortcuts,
/// home-screen widgets) into Flutter and keeps the widget summaries up to date.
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

  /// Pushes the balance and account summaries to the Android home-screen
  /// widgets (balance, Scan & pay and accounts).
  Future<void> updateWidget(AppState state) async {
    if (!_supported || !state.initialized) return;
    try {
      final payload = buildWidgetPayload(state);
      final encoded = jsonEncode(payload);
      if (encoded == _lastWidgetPayload) return;
      _lastWidgetPayload = encoded;
      await _channel.invokeMethod('updateWidget', payload);
    } catch (_) {
      // Widget updates are best-effort; retry on the next ledger change.
      _lastWidgetPayload = null;
    }
  }
}
