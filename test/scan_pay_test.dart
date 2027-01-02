import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monee/data/app_state.dart';
import 'package:monee/data/models.dart';
import 'package:monee/data/quick_actions.dart';
import 'package:monee/data/upi.dart';
import 'package:monee/data/upi_launcher.dart';
import 'package:monee/screens/scan_pay_flow.dart';
import 'package:monee/theme/app_theme.dart';
import 'package:monee/widgets/transaction_tile.dart';
import 'package:monee/widgets/ui.dart';
import 'package:provider/provider.dart';

class _TestScanPayState extends AppState {
  final Account _account = Account(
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

  final Category _category = Category(
    id: 'cat_food',
    name: 'Food',
    color: 0xFFD49A3F,
    icon: 'restaurant',
    isIncome: false,
    sortOrder: 0,
    createdAt: DateTime(2026, 1, 1),
  );

  double balance = 5000;
  Tx? saved;
  String? rememberedAccountId;
  String? rememberedCategoryId;
  String? payeeTitle;
  String? rememberedPayeeAddress;
  String? rememberedPayeeCategoryId;
  String? rememberedPayeeTitle;
  String? registeredTxId;
  String? registeredUri;
  String? registeredPackage;

  @override
  List<Account> get scanPayAccounts => [_account];

  @override
  List<Category> get scanPayCategories => [_category];

  @override
  String? scanPayDefaultAccountId() => _account.id;

  @override
  String? scanPayDefaultCategoryId({String? payeeAddress}) => _category.id;

  @override
  String? scanPayRememberedTitle(String? payeeAddress) => payeeTitle;

  @override
  Account? accountById(String? id) => id == _account.id ? _account : null;

  @override
  double accountBalance(String accountId) => accountId == _account.id ? balance : 0;

  @override
  double get homeTotalBalanceBase => balance;

  @override
  Category? categoryById(String? id) => id == _category.id ? _category : null;

  @override
  Future<void> saveTransaction(Tx tx, {bool log = true}) async {
    saved = tx;
  }

  @override
  Future<void> rememberScanPayChoice(String accountId, String categoryId) async {
    rememberedAccountId = accountId;
    rememberedCategoryId = categoryId;
  }

  @override
  Future<void> registerUpiAttempt({
    required String txId,
    required String uri,
    String? packageName,
    DateTime? startedAt,
  }) async {
    registeredTxId = txId;
    registeredUri = uri;
    registeredPackage = packageName;
  }

  @override
  Future<void> rememberScanPayPayee({
    required String payeeAddress,
    required String categoryId,
    required String title,
  }) async {
    rememberedPayeeAddress = payeeAddress;
    rememberedPayeeCategoryId = categoryId;
    rememberedPayeeTitle = title;
  }
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _swipeToPay(WidgetTester tester) async {
  final finder = find.byKey(const Key('scan-pay-swipe'));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  final width = tester.getSize(finder).width;
  await tester.drag(finder, Offset(width, 0));
  await tester.pumpAndSettle();
}

void main() {
  group('UPI QR parsing', () {
    test('reads payee, fixed amount and merchant fields', () {
      final request = parseUpiQr(
        'upi://pay?pa=chaiwala@okaxis&pn=Chai%20Wala&am=450.50&cu=INR'
        '&tr=TR12345&mc=5814&mode=05&purpose=Food&sign=abc%3D',
      );
      expect(request, isNotNull);
      expect(request!.payeeAddress, 'chaiwala@okaxis');
      expect(request.payeeName, 'Chai Wala');
      expect(request.amount, 450.5);
      expect(request.hasFixedAmount, isTrue);
      expect(request.currency, 'INR');
      expect(request.transactionReference, 'TR12345');
      expect(request.merchantCode, '5814');
      expect(request.displayPayeeName, 'Chai Wala');
      expect(request.maskedPayeeAddress, 'ch•••@okaxis');
      expect(request.parameters['purpose'], 'Food');
      expect(request.parameters['mode'], '05');
      expect(request.suggestedTitle, 'Chai Wala');
    });

    test('accepts uppercase scheme and host, and empty am as open amount', () {
      final upper = parseUpiQr('UPI://PAY?pa=shop@ybl&pn=Shop&cu=inr');
      expect(upper, isNotNull);
      expect(upper!.amount, isNull);
      expect(upper.hasFixedAmount, isFalse);
      expect(upper.currency, 'INR');

      final emptyAmount = parseUpiQr('upi://pay?pa=shop@ybl&am=&cu=');
      expect(emptyAmount, isNotNull);
      expect(emptyAmount!.amount, isNull);
      expect(emptyAmount.currency, 'INR');
    });

    test('suggests title and payee name from fallbacks', () {
      final withNote = parseUpiQr('upi://pay?pa=shop@ybl&tn=Evening%20tea')!;
      expect(withNote.suggestedTitle, 'Evening tea');
      expect(withNote.displayPayeeName, 'shop');

      final bare = parseUpiQr('upi://pay?pa=shop@ybl')!;
      expect(bare.suggestedTitle, 'shop');
      expect(bare.displayPayeeName, 'shop');
      expect(bare.maskedPayeeAddress, 'sh•••@ybl');
    });

    test('masks short UPI handles safely', () {
      expect(maskUpiId('a@ybl'), 'a•••@ybl');
      expect(maskUpiId('ab@ybl'), 'a•••@ybl');
      expect(maskUpiId('abc@ybl'), 'ab•••@ybl');
      expect(maskUpiId('not-a-vpa'), '••••');
    });

    test('rejects anything that is not a valid INR UPI payment link', () {
      const invalid = [
        '',
        '   ',
        'hello world',
        'https://pay?pa=shop@ybl',
        'upi://send?pa=shop@ybl',
        'upi://pay',
        'upi://pay?pa=',
        'upi://pay?pa=plainaddress',
        'upi://pay?pa=shop%20name@ybl',
        'upi://pay?pa=shop@ybl&cu=USD',
        'upi://pay?pa=shop@ybl&am=0',
        'upi://pay?pa=shop@ybl&am=0.00',
        'upi://pay?pa=shop@ybl&am=-10',
        'upi://pay?pa=shop@ybl&am=12.345',
        'upi://pay?pa=shop@ybl&am=12,5',
        'upi://pay?pa=shop@ybl&am=ten',
      ];
      for (final raw in invalid) {
        expect(parseUpiQr(raw), isNull, reason: raw);
      }
    });
  });

  group('UPI payment link building', () {
    test('preserves merchant fields and overrides amount, currency and note', () {
      final request = parseUpiQr(
        'upi://pay?pa=chaiwala@okaxis&pn=Chai%20Wala&am=450.00&cu=INR'
        '&tr=TR12345&mc=5814&mode=05&purpose=Food&sign=abc%3D&tn=Old',
      )!;
      final uri = buildUpiPayUri(request, amount: 275.5, note: 'Evening chai & snacks');
      expect(uri, startsWith('upi://pay?'));
      final parsed = Uri.parse(uri);
      expect(parsed.queryParameters['pa'], 'chaiwala@okaxis');
      expect(parsed.queryParameters['pn'], 'Chai Wala');
      expect(parsed.queryParameters['am'], '275.50');
      expect(parsed.queryParameters['cu'], 'INR');
      expect(parsed.queryParameters['tn'], 'Evening chai & snacks');
      expect(parsed.queryParameters['tr'], 'TR12345');
      expect(parsed.queryParameters['mc'], '5814');
      expect(parsed.queryParameters['mode'], '05');
      expect(parsed.queryParameters['purpose'], 'Food');
      expect(parsed.queryParameters['sign'], 'abc=');
    });

    test('keeps the original note when no replacement is passed', () {
      final request = parseUpiQr('upi://pay?pa=shop@ybl&am=10&tn=Tea')!;
      final uri = Uri.parse(buildUpiPayUri(request, amount: 12));
      expect(uri.queryParameters['am'], '12.00');
      expect(uri.queryParameters['tn'], 'Tea');
      final cleared = Uri.parse(buildUpiPayUri(request, amount: 12, note: ''));
      expect(cleared.queryParameters.containsKey('tn'), isFalse);
    });

    test('refuses non-positive amounts', () {
      final request = parseUpiQr('upi://pay?pa=shop@ybl')!;
      expect(() => buildUpiPayUri(request, amount: 0), throwsArgumentError);
      expect(() => buildUpiPayUri(request, amount: -5), throwsArgumentError);
      expect(() => buildUpiPayUri(request, amount: double.nan), throwsArgumentError);
    });

    test('formats amounts for UPI and display', () {
      expect(formatUpiAmount(450), '450.00');
      expect(formatUpiAmount(12.5), '12.50');
      expect(formatInr(450), '₹450.00');
      expect(formatInr(12.5), '₹12.50');
    });
  });

  group('native launch results', () {
    test('parses bridge strings', () {
      expect(parseUpiLaunchResult('started'), UpiLaunchOutcome.started);
      expect(parseUpiLaunchResult('no_app'), UpiLaunchOutcome.noApp);
      expect(parseUpiLaunchResult('invalid'), UpiLaunchOutcome.invalid);
      expect(parseUpiLaunchResult('failed:boom'), UpiLaunchOutcome.failed);
      expect(parseUpiLaunchResult(null), UpiLaunchOutcome.failed);
    });

    test('explains blocked launches in plain language', () {
      expect(upiLaunchErrorMessage(UpiLaunchOutcome.noApp), contains('No UPI app'));
      expect(upiLaunchErrorMessage(UpiLaunchOutcome.invalid), contains('valid UPI'));
      expect(upiLaunchErrorMessage(UpiLaunchOutcome.failed), contains('Could not open'));
      expect(upiLaunchErrorMessage(UpiLaunchOutcome.started), isEmpty);
    });
  });

  group('scan & pay settings', () {
    test('defaults are enabled with last-used account and category', () {
      const settings = AppSettings();
      expect(settings.scanPayEnabled, isTrue);
      expect(settings.scanPayAccountMode, kScanPayModeLast);
      expect(settings.scanPayCategoryMode, kScanPayModeLast);
      expect(settings.scanPayAccountId, isNull);
      expect(settings.scanPayCategoryId, isNull);
      expect(settings.scanPayLastAccountId, isNull);
      expect(settings.scanPayLastCategoryId, isNull);
      expect(settings.scanPayRetrySeconds, 60);
      expect(kScanPayRetryMinSeconds, 15);
      expect(kScanPayRetryMaxSeconds, 300);
    });

    test('retry window round trips and clamps to its bounds', () {
      final restored = AppSettings.fromJson(const AppSettings(scanPayRetrySeconds: 120).toJson());
      expect(restored.scanPayRetrySeconds, 120);
      expect(const AppSettings().copyWith(scanPayRetrySeconds: 75).scanPayRetrySeconds, 75);
      expect(AppSettings.fromJson(const {'scanPayRetrySeconds': 5}).scanPayRetrySeconds, 15);
      expect(AppSettings.fromJson(const {'scanPayRetrySeconds': 9999}).scanPayRetrySeconds, 300);
      expect(AppSettings.fromJson(const {'scanPayRetrySeconds': 'junk'}).scanPayRetrySeconds, 60);
      expect(const AppSettings().copyWith(scanPayRetrySeconds: 1).scanPayRetrySeconds, 15);
      expect(retryWindowLabel(45), '45 seconds');
      expect(retryWindowLabel(60), '1 minute');
      expect(retryWindowLabel(120), '2 minutes');
      expect(retryWindowLabel(90), '1 minute 30 s');
    });

    test('round trips through JSON and keeps legacy JSON compatible', () {
      const settings = AppSettings(
        scanPayEnabled: false,
        scanPayAccountMode: kScanPayModeFixed,
        scanPayAccountId: 'acc_hdfc',
        scanPayCategoryMode: kScanPayModeAsk,
        scanPayLastAccountId: 'acc_cash',
        scanPayLastCategoryId: 'cat_food',
      );
      final restored = AppSettings.fromJson(settings.toJson());
      expect(restored.scanPayEnabled, isFalse);
      expect(restored.scanPayAccountMode, kScanPayModeFixed);
      expect(restored.scanPayAccountId, 'acc_hdfc');
      expect(restored.scanPayCategoryMode, kScanPayModeAsk);
      expect(restored.scanPayLastAccountId, 'acc_cash');
      expect(restored.scanPayLastCategoryId, 'cat_food');

      final legacy = AppSettings.fromJson(const {'onboardingDone': true});
      expect(legacy.scanPayEnabled, isTrue);
      expect(legacy.scanPayAccountMode, kScanPayModeLast);
      expect(legacy.scanPayCategoryMode, kScanPayModeLast);

      final junk = AppSettings.fromJson(const {
        'scanPayAccountMode': 'something-else',
        'scanPayCategoryMode': 42,
      });
      expect(junk.scanPayAccountMode, kScanPayModeLast);
      expect(junk.scanPayCategoryMode, kScanPayModeLast);
    });

    test('copyWith preserves unset values and can clear nullable ids', () {
      const settings = AppSettings(
        scanPayAccountMode: kScanPayModeFixed,
        scanPayAccountId: 'acc_hdfc',
        scanPayLastAccountId: 'acc_cash',
      );
      final unchanged = settings.copyWith(scanPayEnabled: false);
      expect(unchanged.scanPayAccountMode, kScanPayModeFixed);
      expect(unchanged.scanPayAccountId, 'acc_hdfc');
      expect(unchanged.scanPayLastAccountId, 'acc_cash');
      final cleared = settings.copyWith(scanPayAccountId: null, scanPayLastAccountId: null);
      expect(cleared.scanPayAccountId, isNull);
      expect(cleared.scanPayLastAccountId, isNull);
    });

    test('account resolver honours ask, fixed, remembered and first fallbacks', () {
      final ids = ['acc_a', 'acc_b'];
      expect(resolveScanPayAccountId(availableIds: const [], mode: kScanPayModeLast), isNull);
      expect(resolveScanPayAccountId(availableIds: ids, mode: kScanPayModeAsk, preferred: 'acc_a', remembered: 'acc_b'), isNull);
      expect(resolveScanPayAccountId(availableIds: ids, mode: kScanPayModeFixed, preferred: 'acc_b', remembered: 'acc_a'), 'acc_b');
      expect(resolveScanPayAccountId(availableIds: ids, mode: kScanPayModeFixed, preferred: 'gone', remembered: 'acc_a'), 'acc_a');
      expect(resolveScanPayAccountId(availableIds: ids, mode: kScanPayModeFixed, preferred: null, remembered: 'gone'), 'acc_a');
      expect(resolveScanPayAccountId(availableIds: ids, mode: kScanPayModeLast, remembered: 'acc_b'), 'acc_b');
      expect(resolveScanPayAccountId(availableIds: ids, mode: kScanPayModeLast, remembered: 'gone'), 'acc_a');
    });

    test('category resolver prefers the fallback category before the first one', () {
      final ids = ['cat_food', 'cat_uncategorized', 'cat_transport'];
      expect(resolveScanPayCategoryId(availableIds: const [], mode: kScanPayModeLast, fallbackId: 'cat_uncategorized'), isNull);
      expect(resolveScanPayCategoryId(availableIds: ids, mode: kScanPayModeAsk, fallbackId: 'cat_uncategorized'), isNull);
      expect(
        resolveScanPayCategoryId(availableIds: ids, mode: kScanPayModeFixed, preferred: 'cat_transport', remembered: 'cat_food', fallbackId: 'cat_uncategorized'),
        'cat_transport',
      );
      expect(
        resolveScanPayCategoryId(availableIds: ids, mode: kScanPayModeLast, remembered: 'cat_food', fallbackId: 'cat_uncategorized'),
        'cat_food',
      );
      expect(
        resolveScanPayCategoryId(availableIds: ids, mode: kScanPayModeLast, remembered: 'gone', fallbackId: 'cat_uncategorized'),
        'cat_uncategorized',
      );
      expect(
        resolveScanPayCategoryId(availableIds: ids, mode: kScanPayModeLast, remembered: null, fallbackId: 'gone'),
        'cat_food',
      );
      expect(
        resolveScanPayCategoryId(
          availableIds: ids,
          mode: kScanPayModeLast,
          remembered: 'cat_food',
          payeeRemembered: 'cat_transport',
          fallbackId: 'cat_uncategorized',
        ),
        'cat_transport',
      );
      expect(
        resolveScanPayCategoryId(
          availableIds: ids,
          mode: kScanPayModeFixed,
          preferred: 'cat_uncategorized',
          remembered: 'cat_food',
          payeeRemembered: 'cat_transport',
          fallbackId: 'cat_uncategorized',
        ),
        'cat_uncategorized',
      );
      expect(
        resolveScanPayCategoryId(
          availableIds: ids,
          mode: kScanPayModeLast,
          remembered: 'cat_food',
          payeeRemembered: 'gone',
          fallbackId: 'cat_uncategorized',
        ),
        'cat_food',
      );
    });

    test('per-payee memory and installed UPI apps round trip safely', () {
      const settings = AppSettings(
        defaultUpiAppPackage: 'com.phonepe.app',
        defaultUpiAppLabel: 'PhonePe',
        scanPayUpiCategories: {'chaiwala@okaxis': 'cat_food'},
        scanPayUpiTitles: {'chaiwala@okaxis': 'Office chai'},
      );
      final restored = AppSettings.fromJson(settings.toJson());
      expect(restored.defaultUpiAppPackage, 'com.phonepe.app');
      expect(restored.defaultUpiAppLabel, 'PhonePe');
      expect(restored.scanPayUpiCategories['chaiwala@okaxis'], 'cat_food');
      expect(restored.scanPayUpiTitles['chaiwala@okaxis'], 'Office chai');
      final legacy = AppSettings.fromJson(const {'onboardingDone': true});
      expect(legacy.defaultUpiAppPackage, isNull);
      expect(legacy.scanPayUpiCategories, isEmpty);
      expect(legacy.scanPayUpiTitles, isEmpty);
      final cleared = settings.copyWith(defaultUpiAppPackage: null, defaultUpiAppLabel: null);
      expect(cleared.defaultUpiAppPackage, isNull);
      expect(cleared.defaultUpiAppLabel, isNull);
      final clearedMaps = settings.copyWith(
        scanPayUpiCategories: const {},
        scanPayUpiTitles: const {},
      );
      expect(clearedMaps.scanPayUpiCategories, isEmpty);
      expect(clearedMaps.scanPayUpiTitles, isEmpty);

      final apps = parseUpiAppList([
        {'package': 'com.phonepe.app', 'label': 'PhonePe'},
        {'package': 'com.phonepe.app', 'label': 'Duplicate'},
        {'package': 'com.google.android.apps.nbu.paisa.user', 'label': ''},
        {'label': 'No package'},
        'junk',
      ]);
      expect(apps, hasLength(2));
      expect(apps[0].packageName, 'com.phonepe.app');
      expect(apps[0].label, 'PhonePe');
      expect(apps[1].label, 'com.google.android.apps.nbu.paisa.user');
      expect(parseUpiAppList(null), isEmpty);
      expect(parseUpiAppList('junk'), isEmpty);
    });
  });

  group('payment sheet', () {
    testWidgets('fixed-amount QR locks the amount and records it automatically after opening a UPI app', (tester) async {
      final state = _TestScanPayState();
      final request = parseUpiQr(
        'upi://pay?pa=chaiwala@okaxis&pn=Chai%20Wala&am=450.00&cu=INR&tr=TR123&mc=5814&mode=05&purpose=Food',
      )!;
      final launched = <String>[];
      Tx? result;

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    result = await showGlassSheet<Tx>(
                      context,
                      (_) => ScanPaySheet(
                        request: request,
                        payHandler: (uri) async {
                          launched.add(uri);
                          return true;
                        },
                      ),
                      scrollable: false,
                    );
                  },
                  child: const Text('open sheet'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open sheet'));
      await tester.pumpAndSettle();

      expect(find.text('Confirm payment'), findsOneWidget);
      expect(find.text('₹450.00'), findsOneWidget);
      expect(find.text('Amount set by this QR'), findsOneWidget);
      expect(find.byKey(const Key('scan-pay-amount')), findsNothing);
      expect(find.text('HDFC Savings · INR'), findsOneWidget);
      expect(find.byKey(const Key('scan-pay-account-strip')), findsOneWidget);
      expect(find.byKey(const Key('scan-pay-account-acc_inr')), findsOneWidget);
      expect(find.byKey(const Key('scan-pay-category-strip')), findsOneWidget);
      expect(find.byKey(const Key('scan-pay-category-cat_food')), findsOneWidget);
      expect(find.byKey(const Key('scan-pay-receipt')), findsOneWidget);
      expect(find.text('Add receipt photo'), findsOneWidget);
      expect(find.byKey(const Key('scan-pay-balance-preview')), findsOneWidget);
      expect(find.byKey(const Key('scan-pay-remaining')), findsOneWidget);
      expect(find.text(state.money(4550, currency: 'INR')), findsOneWidget);
      expect(find.text('Swipe to pay ₹450.00'), findsOneWidget);
      final fundedThumb = tester.widget<Container>(find.byKey(const Key('scan-pay-swipe-thumb')));
      expect((fundedThumb.decoration as BoxDecoration).color, MoneeColors.mint);
      expect(state.saved, isNull);

      await _swipeToPay(tester);

      // No extra confirmation step: the expense is recorded as soon as the
      // UPI app opens.
      expect(find.text('Did you complete this payment?'), findsNothing);
      expect(find.text('I paid — record expense'), findsNothing);
      expect(find.text('Confirm payment'), findsNothing);
      expect(state.saved, isNotNull);
      expect(result, same(state.saved));
      expect(launched, hasLength(1));
      final uri = Uri.parse(launched.single);
      expect(uri.queryParameters['pa'], 'chaiwala@okaxis');
      expect(uri.queryParameters['am'], '450.00');
      expect(uri.queryParameters['tr'], 'TR123');
      expect(uri.queryParameters['mc'], '5814');
      expect(uri.queryParameters['mode'], '05');
      expect(uri.queryParameters['purpose'], 'Food');
      expect(uri.queryParameters['tn'], 'Chai Wala');

      final tx = state.saved!;
      expect(tx.title, 'Chai Wala');
      expect(tx.amount, -450.0);
      expect(tx.accountId, 'acc_inr');
      expect(tx.categoryId, 'cat_food');
      expect(tx.photoPath, isNull);
      expect(tx.isPaid, isTrue);
      expect(tx.type, TxType.expense);
      expect(tx.recurrence, Recurrence.none);
      expect(tx.note, contains('UPI'));
      expect(tx.note, contains('Ref TR123'));
      expect(state.rememberedAccountId, 'acc_inr');
      expect(state.rememberedCategoryId, 'cat_food');
      expect(state.rememberedPayeeAddress, 'chaiwala@okaxis');
      expect(state.rememberedPayeeCategoryId, 'cat_food');
      expect(state.rememberedPayeeTitle, 'Chai Wala');
      // The exact link launched for this expense is kept so Activity can
      // retry it without rebuilding or adding another entry.
      expect(state.registeredTxId, tx.id);
      expect(state.registeredUri, launched.single);
      expect(state.registeredPackage, isNull);
    });

    testWidgets('open-amount QR needs a typed amount and sends the edited title as note', (tester) async {
      final state = _TestScanPayState()..payeeTitle = 'My cafe';
      final request = parseUpiQr('upi://pay?pa=cafe@ybl&pn=Cafe&cu=INR&tr=REF9&tn=Old')!;
      final launched = <String>[];
      Tx? result;

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    result = await showGlassSheet<Tx>(
                      context,
                      (_) => ScanPaySheet(
                        request: request,
                        payHandler: (uri) async {
                          launched.add(uri);
                          return true;
                        },
                      ),
                      scrollable: false,
                    );
                  },
                  child: const Text('open sheet'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open sheet'));
      await tester.pumpAndSettle();

      expect(find.text('Confirm payment'), findsOneWidget);
      expect(find.text('Enter the amount to pay in INR'), findsOneWidget);
      expect(find.byKey(const Key('scan-pay-amount')), findsOneWidget);

      // The remembered title for this UPI ID wins over the QR's payee name.
      final titleEditable = tester.widget<EditableText>(
        find.descendant(of: find.byKey(const Key('scan-pay-title')), matching: find.byType(EditableText)),
      );
      expect(titleEditable.controller.text, 'My cafe');

      // The amount box is focused as soon as the sheet opens.
      final amountEditable = tester.widget<EditableText>(
        find.descendant(of: find.byKey(const Key('scan-pay-amount')), matching: find.byType(EditableText)),
      );
      expect(amountEditable.focusNode.hasFocus, isTrue);

      // Swiping does nothing until an amount is entered.
      await _swipeToPay(tester);
      expect(launched, isEmpty);
      expect(state.saved, isNull);
      expect(find.text('Confirm payment'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('scan-pay-amount')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('scan-pay-amount')), '250.5');
      await tester.pump();
      expect(find.text('Swipe to pay ₹250.50'), findsOneWidget);
      expect(find.text(state.money(4749.5, currency: 'INR')), findsOneWidget);

      final titleField = find.descendant(
        of: find.byKey(const Key('scan-pay-title')),
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(titleField);
      await tester.pumpAndSettle();
      await tester.enterText(titleField, 'Evening chai');
      await tester.pump();

      await _swipeToPay(tester);

      expect(find.text('Did you complete this payment?'), findsNothing);
      expect(find.text('Confirm payment'), findsNothing);
      expect(launched, hasLength(1));
      expect(result, isNotNull);
      expect(state.saved, same(result));
      expect(state.saved!.title, 'Evening chai');
      expect(state.saved!.amount, -250.5);
      expect(state.saved!.note, contains('Ref REF9'));
      final uri = Uri.parse(launched.single);
      expect(uri.queryParameters['am'], '250.50');
      expect(uri.queryParameters['tn'], 'Evening chai');
      expect(uri.queryParameters['cu'], 'INR');
      expect(uri.queryParameters['tr'], 'REF9');
      expect(state.rememberedPayeeAddress, 'cafe@ybl');
      expect(state.rememberedPayeeCategoryId, 'cat_food');
      expect(state.rememberedPayeeTitle, 'Evening chai');
    });

    testWidgets('receipt photo row opens the camera or gallery picker and nothing is saved if no UPI app opens', (tester) async {
      final state = _TestScanPayState();
      final request = parseUpiQr('upi://pay?pa=cafe@ybl&pn=Cafe&am=80&cu=INR')!;
      var launchAttempts = 0;

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    await showGlassSheet<Tx>(
                      context,
                      (_) => ScanPaySheet(
                        request: request,
                        payHandler: (_) async {
                          launchAttempts++;
                          return false;
                        },
                      ),
                      scrollable: false,
                    );
                  },
                  child: const Text('open sheet'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open sheet'));
      await tester.pumpAndSettle();

      await _tapVisible(tester, find.byKey(const Key('scan-pay-receipt')));
      expect(find.text('Receipt photo'), findsOneWidget);
      expect(find.text('Take photo'), findsOneWidget);
      expect(find.text('Choose from gallery'), findsOneWidget);
      // Close the photo sheet without picking a file.
      Navigator.of(tester.element(find.text('Take photo'))).pop();
      await tester.pumpAndSettle();
      expect(find.text('Confirm payment'), findsOneWidget);

      // A failed launch leaves the sheet open and records nothing.
      await _swipeToPay(tester);
      expect(launchAttempts, 1);
      expect(state.saved, isNull);
      expect(find.text('Confirm payment'), findsOneWidget);
    });

    testWidgets('warns in red when funds are short but still lets the user swipe to pay', (tester) async {
      final state = _TestScanPayState()..balance = 100;
      final request = parseUpiQr('upi://pay?pa=chaiwala@okaxis&pn=Chai%20Wala&am=450&cu=INR')!;
      var launchAttempts = 0;

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    await showGlassSheet<Tx>(
                      context,
                      (_) => ScanPaySheet(
                        request: request,
                        payHandler: (_) async {
                          launchAttempts++;
                          return true;
                        },
                      ),
                      scrollable: false,
                    );
                  },
                  child: const Text('open sheet'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open sheet'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('scan-pay-account-strip')), findsOneWidget);
      expect(find.byKey(const Key('scan-pay-category-strip')), findsOneWidget);
      expect(find.text('Not enough money in HDFC Savings'), findsOneWidget);
      expect(find.byKey(const Key('scan-pay-shortfall')), findsOneWidget);
      expect(find.textContaining('Short by ₹350.00'), findsOneWidget);
      expect(find.textContaining('you can still pay'), findsOneWidget);
      expect(find.text('Swipe to pay ₹450.00 anyway'), findsOneWidget);
      final shortThumb = tester.widget<Container>(find.byKey(const Key('scan-pay-swipe-thumb')));
      expect((shortThumb.decoration as BoxDecoration).color, MoneeColors.coral);

      // The shortfall is a warning, not a block: the user can still pay.
      await _swipeToPay(tester);
      expect(launchAttempts, 1);
      expect(state.saved, isNotNull);
      expect(state.saved!.amount, -450.0);
      expect(find.text('Confirm payment'), findsNothing);
      expect(find.text('Not enough money in HDFC Savings'), findsNothing);
    });
  });

  group('Home-screen widget payload', () {
    test('includes balance, accounts and Scan & pay state', () {
      final state = _TestScanPayState()
        ..initialized = true
        ..settings = const AppSettings(onboardingDone: true);

      final payload = buildWidgetPayload(state);
      expect(payload['label'], 'Total balance');
      expect(payload['balance'], state.money(5000));
      expect(payload['scanPayEnabled'], isTrue);
      expect(payload['subtitle'], 'Tap to add a transaction');

      final accounts = jsonDecode(payload['accounts']! as String) as List<dynamic>;
      expect(accounts, hasLength(1));
      final account = accounts.single as Map<String, dynamic>;
      expect(account['name'], 'HDFC Savings');
      expect(account['balance'], state.money(5000, currency: 'INR'));
      expect(account['color'], 0xFF2EC4A0);
    });

    test('masks every amount when Hide amounts is on', () {
      final state = _TestScanPayState()
        ..initialized = true
        ..settings = const AppSettings(onboardingDone: true, hideAmounts: true);

      final payload = buildWidgetPayload(state);
      expect(payload['balance'], '••••');
      expect(payload['subtitle'], 'Tap to add a transaction');
      final accounts = jsonDecode(payload['accounts']! as String) as List<dynamic>;
      expect((accounts.single as Map<String, dynamic>)['balance'], '••••');
    });

    test('hides accounts before onboarding and reports when Scan & pay is off', () {
      final state = _TestScanPayState()
        ..initialized = true
        ..settings = const AppSettings(scanPayEnabled: false);

      final payload = buildWidgetPayload(state);
      expect(payload['balance'], '••••');
      expect(payload['subtitle'], 'Tap to open Monee');
      expect(payload['scanPayEnabled'], isFalse);
      expect(jsonDecode(payload['accounts']! as String), isEmpty);
    });
  });

  group('Activity amounts', () {
    testWidgets('expenses keep a minus sign even when displayed as absolute values', (tester) async {
      final state = _TestScanPayState();
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(
              body: Column(
                children: [
                  MoneyText(-450, currency: 'INR', signed: true, absolute: true),
                  MoneyText(1200, currency: 'INR', signed: true, absolute: true),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('-₹450.00'), findsOneWidget);
      expect(find.text('+₹1,200.00'), findsOneWidget);
      expect(find.text('+₹450.00'), findsNothing);
    });

    testWidgets('activity tiles color expenses red and income mint', (tester) async {
      final state = _TestScanPayState()
        ..settings = const AppSettings(baseCurrency: 'INR');
      final now = DateTime(2026, 1, 1, 10);
      final expense = Tx(
        id: 'tx_expense',
        title: 'Chai',
        amount: -450,
        categoryId: 'cat_food',
        accountId: 'acc_inr',
        note: '',
        date: now,
        createdAt: now,
        updatedAt: now,
        isPaid: true,
        type: TxType.expense,
        recurrence: Recurrence.none,
        interval: 1,
        goalContribution: false,
      );
      final income = expense.copyWith(id: 'tx_income', title: 'Salary', amount: 1200, type: TxType.income);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Column(
                children: [
                  TransactionTile(tx: expense),
                  TransactionTile(tx: income),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final expenseText = tester.widget<Text>(find.text('-₹450.00'));
      final incomeText = tester.widget<Text>(find.text('+₹1,200.00'));
      expect(expenseText.style?.color, AppTheme.light.colorScheme.error);
      expect(incomeText.style?.color, AppTheme.light.colorScheme.primary);
      expect(expenseText.style?.color, isNot(incomeText.style?.color));
    });
  });
}
