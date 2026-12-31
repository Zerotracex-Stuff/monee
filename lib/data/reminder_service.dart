import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';
import 'models.dart';

/// One local bill reminder handed to the Android alarm scheduler.
class BillReminder {
  final int id;
  final String title;
  final String body;
  final DateTime when;
  final String key;

  const BillReminder({
    required this.id,
    required this.title,
    required this.body,
    required this.when,
    required this.key,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'body': body,
        'when': when.millisecondsSinceEpoch,
      };
}

/// Stable 31-bit id (FNV-1a) so re-syncs replace the right notification.
int reminderIdFor(String key) {
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return hash & 0x7fffffff;
}

DateTime _dueTime(DateTime day, DateTime now) {
  final at = DateTime(day.year, day.month, day.day, 9, 0);
  if (at.isAfter(now.add(const Duration(minutes: 1)))) return at;
  // Already past 9am on the due day: remind soon instead of skipping it, at a
  // stable quarter-hour mark so repeated ledger syncs do not keep pushing the
  // alarm further into the future.
  final target = now.add(const Duration(minutes: 30));
  final nextQuarter = ((target.minute ~/ 15) + 1) * 15;
  return DateTime(target.year, target.month, target.day, target.hour, nextQuarter);
}

String _relativeDay(AppState state, DateTime day, DateTime today) {
  final d = DateTime(day.year, day.month, day.day);
  final diff = d.difference(today).inDays;
  if (diff <= 0) return 'today';
  if (diff == 1) return 'tomorrow';
  return 'on ${state.formatDateShort(d)}';
}

/// Builds the reminders Monee should show for unpaid bills and the next
/// occurrence of recurring entries within [horizonDays].
List<BillReminder> buildBillReminders(
  AppState state, {
  DateTime? nowOverride,
  int horizonDays = 45,
  int maxCount = 32,
}) {
  final now = nowOverride ?? DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final horizon = today.add(Duration(days: horizonDays));
  final seen = <String>{};
  final out = <BillReminder>[];
  final hide = state.settings.hideAmounts;

  void add(String baseKey, String title, String body, DateTime when) {
    if (out.length >= maxCount) return;
    if (!seen.add(baseKey)) return;
    final key = '$baseKey@${when.millisecondsSinceEpoch}';
    out.add(BillReminder(id: reminderIdFor(key), title: title, body: body, when: when, key: key));
  }

  // Unpaid items (upcoming bills, scheduled payments, the next recurring bill).
  for (final tx in state.transactions) {
    if (tx.isPaid || tx.amount == 0) continue;
    if (tx.categoryId == kTransferCategory || tx.categoryId == kBalanceCategory) continue;
    final day = DateTime(tx.date.year, tx.date.month, tx.date.day);
    if (day.isBefore(today) || !day.isBefore(horizon)) continue;
    final currency = state.accountById(tx.accountId)?.currency ?? state.settings.baseCurrency;
    final amount = hide ? '' : ' · ${state.signedMoney(tx.amount, currency: currency)}';
    final title = tx.title.trim().isEmpty ? tx.type.label : tx.title.trim();
    add(
      '${tx.title}|${tx.accountId}|${tx.amount.toStringAsFixed(2)}|${day.year}-${day.month}-${day.day}',
      title,
      'Due ${_relativeDay(state, day, today)}$amount',
      _dueTime(day, now),
    );
  }

  // Recurring entries that are paid keep their next occurrence in the model
  // only after they are posted; project the next date so they get a reminder.
  for (final tx in state.transactions) {
    if (!tx.isPaid || tx.recurrence == Recurrence.none || tx.amount == 0) continue;
    if (tx.type == TxType.transfer) continue;
    final repeats = tx.type == TxType.subscription || tx.type == TxType.repetitive || tx.type == TxType.upcoming;
    if (!repeats) continue;
    var next = state.advanceDate(tx.date, tx.recurrence, tx.interval);
    var guard = 0;
    while (next.isBefore(today) && guard < 5000) {
      next = state.advanceDate(next, tx.recurrence, tx.interval);
      guard++;
    }
    if (next.isBefore(today) || !next.isBefore(horizon)) continue;
    if (tx.endDate != null && next.isAfter(tx.endDate!)) continue;
    final day = DateTime(next.year, next.month, next.day);
    final currency = state.accountById(tx.accountId)?.currency ?? state.settings.baseCurrency;
    final amount = hide ? '' : ' · ${state.signedMoney(tx.amount, currency: currency)}';
    final title = tx.title.trim().isEmpty ? tx.type.label : tx.title.trim();
    add(
      '${tx.title}|${tx.accountId}|${tx.amount.toStringAsFixed(2)}|${day.year}-${day.month}-${day.day}',
      title,
      'Recurring · due ${_relativeDay(state, day, today)}$amount',
      _dueTime(day, now),
    );
  }

  out.sort((a, b) => a.when.compareTo(b.when));
  if (out.length > maxCount) out.removeRange(maxCount, out.length);
  return out;
}

/// Schedules bill reminders with Android's AlarmManager and requests the
/// notification permission on Android 13+.
class ReminderService {
  ReminderService._();
  static final ReminderService instance = ReminderService._();
  static const MethodChannel _channel = MethodChannel('monee/reminders');
  String? _lastPayload;

  bool get _supported => !kIsWeb && Platform.isAndroid;

  Future<bool> requestPermission() async {
    if (!_supported) return true;
    try {
      final granted = await _channel.invokeMethod<bool>('requestPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> sync(AppState state) async {
    if (!_supported || !state.initialized) return;
    try {
      final reminders = state.settings.remindersEnabled ? buildBillReminders(state) : const <BillReminder>[];
      final payload = reminders
          .map((r) => '${r.id}:${r.when.millisecondsSinceEpoch}:${r.title}:${r.body}')
          .join('|');
      if (payload == _lastPayload) return;
      _lastPayload = payload;
      await _channel.invokeMethod('sync', {
        'reminders': reminders.map((r) => r.toMap()).toList(),
      });
    } catch (_) {
      // Missing channel in tests or older builds is harmless; retry next sync.
      _lastPayload = null;
    }
  }
}
