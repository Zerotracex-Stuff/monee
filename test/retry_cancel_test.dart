import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monee/data/app_state.dart';
import 'package:monee/data/models.dart';
import 'package:monee/data/upi_launcher.dart';
import 'package:monee/screens/activity_tab.dart';
import 'package:monee/theme/app_theme.dart';
import 'package:monee/widgets/retry_cancel_bar.dart';
import 'package:provider/provider.dart';

const String _testUri = 'upi://pay?pa=chaiwala@okaxis&pn=Chai%20Wala&am=450.00&cu=INR';
const String _testPackage = 'com.phonepe.app';

Tx _makeTx(String id) {
  final when = DateTime(2026, 1, 1, 12);
  return Tx(
    id: id,
    title: 'Chai Wala',
    amount: -450,
    categoryId: 'cat_food',
    accountId: 'acc_inr',
    note: 'Paid ₹450.00 to Chai Wala (chaiwala@okaxis) via UPI',
    date: when,
    createdAt: when,
    updatedAt: when,
    isPaid: true,
    type: TxType.expense,
    recurrence: Recurrence.none,
    interval: 1,
    goalContribution: false,
  );
}

/// Minimal in-memory AppState for retry/cancel tests. The retry map and its
/// public API come from the real AppState; only storage is swapped out.
class _AttemptState extends AppState {
  final List<Tx> txs = [];
  final List<({String uri, String? packageName})> launches = [];
  Tx? _undone;

  static final Category _food = Category(
    id: 'cat_food',
    name: 'Food',
    color: 0xFFD49A3F,
    icon: 'restaurant',
    isIncome: false,
    sortOrder: 0,
    createdAt: DateTime(2026, 1, 1),
  );

  static final Account _account = Account(
    id: 'acc_inr',
    name: 'HDFC Savings',
    icon: 'bank',
    color: 0xFF2EC4A0,
    currency: 'INR',
    initialBalance: 5000,
    sortOrder: 0,
    archived: false,
    createdAt: DateTime(2026, 1, 1),
  );

  @override
  List<Tx> get transactions => List.unmodifiable(txs);

  @override
  Tx? txById(String? id) {
    if (id == null) return null;
    for (final tx in txs) {
      if (tx.id == id) return tx;
    }
    return null;
  }

  @override
  Category? categoryById(String? id) => id == _food.id ? _food : null;

  @override
  String categoryName(String? id) => id == _food.id ? _food.name : 'Uncategorized';

  @override
  Account? accountById(String? id) => id == _account.id ? _account : null;

  @override
  String accountName(String? id) => id == _account.id ? _account.name : 'No account';

  @override
  Future<void> deleteTransaction(String id, {bool log = true}) async {
    final index = txs.indexWhere((t) => t.id == id);
    if (index < 0) return;
    _undone = txs.removeAt(index);
    notifyListeners();
  }

  @override
  Future<void> undoDeleteTransaction() async {
    final tx = _undone;
    if (tx == null) return;
    _undone = null;
    txs.add(tx);
    notifyListeners();
  }
}

Future<void> _pumpBar(
  WidgetTester tester,
  _AttemptState state, {
  String txId = 'tx1',
  Future<void> Function()? onCancel,
}) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: RetryCancelBar(txId: txId, onCancel: onCancel)),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _pumpActivity(WidgetTester tester, _AttemptState state) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: ActivityTab()),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  final t0 = DateTime(2026, 1, 1, 12);

  group('UPI retry attempts', () {
    test('expire after the configured window and ignore missing rows', () async {
      var now = t0;
      final state = _AttemptState()..upiAttemptClock = (() => now);
      state.txs.add(_makeTx('tx1'));
      await state.registerUpiAttempt(
        txId: 'tx1',
        uri: _testUri,
        packageName: _testPackage,
        startedAt: t0,
      );

      expect(state.upiAttemptFor('tx1'), isNotNull);
      expect(state.upiAttemptFor('missing'), isNull);
      now = t0.add(const Duration(seconds: 59));
      expect(state.upiAttemptFor('tx1'), isNotNull);
      now = t0.add(const Duration(seconds: 60));
      expect(state.upiAttemptFor('tx1'), isNull);
    });

    test('retry reopens the same link and app without adding a transaction, and restarts the window', () async {
      var now = t0;
      final state = _AttemptState()..upiAttemptClock = (() => now);
      state.txs.add(_makeTx('tx1'));
      state.upiRetryLauncher = (uri, packageName) async {
        state.launches.add((uri: uri, packageName: packageName));
        return UpiLaunchOutcome.started;
      };
      await state.registerUpiAttempt(
        txId: 'tx1',
        uri: _testUri,
        packageName: _testPackage,
        startedAt: t0,
      );

      now = t0.add(const Duration(seconds: 50));
      expect(await state.retryUpiAttempt('tx1'), UpiLaunchOutcome.started);
      expect(state.launches, hasLength(1));
      expect(state.launches.single.uri, _testUri);
      expect(state.launches.single.packageName, _testPackage);
      expect(state.txs, hasLength(1));

      now = t0.add(const Duration(seconds: 109));
      expect(state.upiAttemptFor('tx1'), isNotNull);
      now = t0.add(const Duration(seconds: 110));
      expect(state.upiAttemptFor('tx1'), isNull);
    });

    test('failed retry leaves the deadline untouched and does not retry after expiry', () async {
      var now = t0;
      final state = _AttemptState()..upiAttemptClock = (() => now);
      state.txs.add(_makeTx('tx1'));
      state.upiRetryLauncher = (_, __) async => UpiLaunchOutcome.noApp;
      await state.registerUpiAttempt(txId: 'tx1', uri: _testUri, startedAt: t0);

      now = t0.add(const Duration(seconds: 50));
      expect(await state.retryUpiAttempt('tx1'), UpiLaunchOutcome.noApp);
      now = t0.add(const Duration(seconds: 60));
      expect(state.upiAttemptFor('tx1'), isNull);
      expect(await state.retryUpiAttempt('tx1'), UpiLaunchOutcome.failed);
    });

    test('cancel removes the expense and undo restores it without reviving retry', () async {
      final state = _AttemptState()..upiAttemptClock = (() => t0);
      state.txs.add(_makeTx('tx1'));
      await state.registerUpiAttempt(
        txId: 'tx1',
        uri: _testUri,
        packageName: _testPackage,
        startedAt: t0,
      );

      expect(await state.cancelUpiAttempt('tx1'), isTrue);
      expect(state.txs, isEmpty);
      expect(state.upiAttemptFor('tx1'), isNull);
      expect(await state.cancelUpiAttempt('tx1'), isFalse);

      await state.undoDeleteTransaction();
      expect(state.txs, hasLength(1));
      expect(state.upiAttemptFor('tx1'), isNull);
    });

    test('shortening the setting applies to an active attempt', () async {
      var now = t0;
      final state = _AttemptState()..upiAttemptClock = (() => now);
      state.txs.add(_makeTx('tx1'));
      await state.registerUpiAttempt(txId: 'tx1', uri: _testUri, startedAt: t0);

      now = t0.add(const Duration(seconds: 40));
      expect(state.upiAttemptFor('tx1'), isNotNull);
      state.settings = const AppSettings(scanPayRetrySeconds: 15);
      expect(state.upiAttemptFor('tx1'), isNull);
    });
  });

  group('RetryCancelBar', () {
    testWidgets('counts down and hides itself when the window ends', (tester) async {
      final state = _AttemptState()
        ..upiAttemptClock = (() => t0)
        ..settings = const AppSettings(scanPayRetrySeconds: 15);
      state.txs.add(_makeTx('tx1'));
      await state.registerUpiAttempt(txId: 'tx1', uri: _testUri, startedAt: t0);
      await _pumpBar(tester, state);

      expect(find.byKey(const Key('upi-countdown-tx1')), findsOneWidget);
      expect(find.text('0:15 left'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      expect(find.text('0:10 left'), findsOneWidget);

      await tester.pump(const Duration(seconds: 10));
      expect(find.byKey(const Key('upi-countdown-tx1')), findsNothing);
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('Retry reopens the same link and app and restarts the countdown', (tester) async {
      final state = _AttemptState()
        ..upiAttemptClock = (() => t0)
        ..settings = const AppSettings(scanPayRetrySeconds: 15);
      state.txs.add(_makeTx('tx1'));
      state.upiRetryLauncher = (uri, packageName) async {
        state.launches.add((uri: uri, packageName: packageName));
        return UpiLaunchOutcome.started;
      };
      await state.registerUpiAttempt(
        txId: 'tx1',
        uri: _testUri,
        packageName: _testPackage,
        startedAt: t0,
      );
      await _pumpBar(tester, state);
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('0:10 left'), findsOneWidget);

      await tester.tap(find.byKey(const Key('upi-retry-tx1')));
      await tester.pump();

      expect(state.launches, hasLength(1));
      expect(state.launches.single.uri, _testUri);
      expect(state.launches.single.packageName, _testPackage);
      expect(state.txs, hasLength(1));
      expect(find.text('0:15 left'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('shows a plain-language error when Retry cannot open a UPI app', (tester) async {
      final state = _AttemptState()
        ..upiAttemptClock = (() => t0)
        ..settings = const AppSettings(scanPayRetrySeconds: 15);
      state.txs.add(_makeTx('tx1'));
      state.upiRetryLauncher = (_, __) async => UpiLaunchOutcome.noApp;
      await state.registerUpiAttempt(txId: 'tx1', uri: _testUri, startedAt: t0);
      await _pumpBar(tester, state);
      await tester.pump(const Duration(seconds: 5));

      await tester.tap(find.byKey(const Key('upi-retry-tx1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('No UPI app found'), findsOneWidget);
      expect(state.txs, hasLength(1));
      // Failed retry keeps the original countdown rather than resetting it.
      expect(find.text('0:10 left'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('calls onCancel instead of deleting on its own', (tester) async {
      final state = _AttemptState()
        ..upiAttemptClock = (() => t0)
        ..settings = const AppSettings(scanPayRetrySeconds: 15);
      state.txs.add(_makeTx('tx1'));
      await state.registerUpiAttempt(txId: 'tx1', uri: _testUri, startedAt: t0);
      var cancelled = 0;
      await _pumpBar(tester, state, onCancel: () async => cancelled++);

      await tester.tap(find.byKey(const Key('upi-cancel-tx1')));
      await tester.pump();

      expect(cancelled, 1);
      expect(state.txs, hasLength(1));

      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Activity Retry / Cancel', () {
    testWidgets('shows inline controls; Cancel removes the row and Undo restores it without retry controls', (tester) async {
      final state = _AttemptState()
        ..upiAttemptClock = (() => t0)
        ..settings = const AppSettings(baseCurrency: 'INR', scanPayRetrySeconds: 60);
      state.txs.add(_makeTx('tx1'));
      await state.registerUpiAttempt(
        txId: 'tx1',
        uri: _testUri,
        packageName: _testPackage,
        startedAt: t0,
      );
      await _pumpActivity(tester, state);

      expect(find.text('Chai Wala'), findsOneWidget);
      expect(find.byKey(const Key('upi-retry-tx1')), findsOneWidget);
      expect(find.byKey(const Key('upi-cancel-tx1')), findsOneWidget);
      expect(find.text('1:00 left'), findsOneWidget);

      await tester.tap(find.byKey(const Key('upi-cancel-tx1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(state.txs, isEmpty);
      expect(find.text('Chai Wala'), findsNothing);
      expect(find.byKey(const Key('upi-retry-tx1')), findsNothing);
      expect(find.text('Payment removed'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(state.txs, hasLength(1));
      expect(find.text('Chai Wala'), findsOneWidget);
      expect(find.byKey(const Key('upi-retry-tx1')), findsNothing);
      expect(find.byKey(const Key('upi-cancel-tx1')), findsNothing);
    });
  });
}
