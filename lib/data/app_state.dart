import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';
import 'cash_flow.dart';
import 'currency.dart';
import 'database.dart';
import 'models.dart';
import 'quick_actions.dart';
import 'reminder_service.dart';
import 'security_service.dart';
import 'upi.dart';
import 'upi_launcher.dart';

const String kPrefsKey = 'monee_settings';
const String kFallbackExpenseCategory = 'cat_uncategorized';
const String kFallbackIncomeCategory = 'cat_other_income';
const String kTransferCategory = 'cat_transfer';
const String kSavingsCategory = 'cat_savings';
const String kDebtCategory = 'cat_debt';
const String kBalanceCategory = 'cat_balance';

/// Picks which available account Scan & pay should preselect.
///
/// * `ask`: nothing is preselected.
/// * `fixed`: the configured account, falling back to the remembered one and
///   then to the first available account when the configured one is gone.
/// * `last`: the remembered account, falling back to the first available one.
///
/// Hidden and archived accounts are removed by [AppState.scanPayAccounts]
/// before this runs, so stale ids never resolve.
String? resolveScanPayAccountId({
  required List<String> availableIds,
  required String mode,
  String? preferred,
  String? remembered,
}) {
  if (availableIds.isEmpty) return null;
  if (mode == kScanPayModeAsk) return null;
  if (mode == kScanPayModeFixed && preferred != null && availableIds.contains(preferred)) {
    return preferred;
  }
  if (remembered != null && availableIds.contains(remembered)) return remembered;
  return availableIds.first;
}

/// Picks which available expense category Scan & pay should preselect.
///
/// Mirrors [resolveScanPayAccountId], but prefers [fallbackId] (usually
/// Uncategorized) when there is nothing remembered yet.
String? resolveScanPayCategoryId({
  required List<String> availableIds,
  required String mode,
  String? preferred,
  String? remembered,
  String? payeeRemembered,
  String? fallbackId,
}) {
  if (availableIds.isEmpty) return null;
  if (mode == kScanPayModeAsk) return null;
  if (mode == kScanPayModeFixed && preferred != null && availableIds.contains(preferred)) {
    return preferred;
  }
  if (payeeRemembered != null && availableIds.contains(payeeRemembered)) {
    return payeeRemembered;
  }
  if (remembered != null && availableIds.contains(remembered)) return remembered;
  if (fallbackId != null && availableIds.contains(fallbackId)) return fallbackId;
  return availableIds.first;
}

class AppState extends ChangeNotifier {
  final DatabaseService _db = DatabaseService();
  final Random _random = Random();
  SharedPreferences? _prefs;

  AppSettings settings = const AppSettings();
  bool initialized = false;
  bool unlocked = false;

  List<Account> _allAccounts = [];
  List<Category> categories = [];
  List<Tx> _allTransactions = [];
  List<Budget> budgets = [];
  List<Goal> goals = [];
  List<SmartTitle> smartTitles = [];
  List<TxTemplate> templates = [];
  List<ScannerTemplate> scannerTemplates = [];
  List<ActivityLog> activity = [];

  final Map<String, UpiAttempt> _upiAttempts = {};
  DateTime Function() upiAttemptClock = DateTime.now;

  /// Test hook that replaces the native UPI launch on Retry.
  Future<UpiLaunchOutcome> Function(String uri, String? packageName)? upiRetryLauncher;

  bool _secretsRevealed = false;
  bool _servicesPaused = false;

  @override
  void notifyListeners() {
    super.notifyListeners();
    if (initialized && !_servicesPaused) {
      // Keep native bill reminders and the home-screen widget in sync with
      // the ledger. Both services are safe no-ops outside Android.
      ReminderService.instance.sync(this);
      QuickActions.instance.updateWidget(this);
    }
  }

  /// Whether hidden savings are temporarily visible for this session.
  bool get secretsRevealed => _secretsRevealed;

  /// Every account including hidden savings. Only for the hidden-savings
  /// manager and backup internals; normal UI reads [accounts].
  List<Account> get allAccounts => List.unmodifiable(_allAccounts);

  int get hiddenAccountCount {
    final hidden = settings.hiddenAccountIds;
    if (hidden.isEmpty) return 0;
    return _allAccounts.where((a) => hidden.contains(a.id)).length;
  }

  /// Accounts visible to the normal UI. Hidden savings disappear from totals,
  /// lists and pickers until revealed for this session.
  List<Account> get accounts {
    final hidden = settings.hiddenAccountIds;
    if (_secretsRevealed || hidden.isEmpty) return _allAccounts;
    return _allAccounts.where((a) => !hidden.contains(a.id)).toList(growable: false);
  }

  /// Transactions visible to the normal UI. Entries belonging to hidden
  /// savings are excluded together with their account.
  List<Tx> get transactions {
    final hidden = settings.hiddenAccountIds;
    if (_secretsRevealed || hidden.isEmpty) return _allTransactions;
    return _allTransactions.where((t) => !hidden.contains(t.accountId)).toList(growable: false);
  }

  Map<String, dynamic>? _undoTx;
  String? _undoLabel;

  String get undoLabel => _undoLabel ?? '';
  bool get canUndo => _undoTx != null;

  String newId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_random.nextInt(1 << 30).toRadixString(36)}';

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(kPrefsKey);
    if (raw != null) {
      try {
        settings = AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        settings = const AppSettings();
      }
    }
    if (settings.rates.isEmpty) {
      settings = settings.copyWith(rates: Map<String, double>.from(kFallbackRates));
      await _persistSettings();
    }
    Haptics.enabled = settings.haptics;

    await _db.open();
    _allAccounts = (await _db.selectAll('accounts', orderBy: 'sortOrder ASC'))
        .map(Account.fromMap)
        .toList();
    categories = (await _db.selectAll('categories', orderBy: 'sortOrder ASC'))
        .map(Category.fromMap)
        .toList();
    _allTransactions = (await _db.selectAll('transactions', orderBy: 'date DESC'))
        .map(Tx.fromMap)
        .toList();
    budgets = (await _db.selectAll('budgets', orderBy: 'createdAt ASC'))
        .map(Budget.fromMap)
        .toList();
    goals = (await _db.selectAll('goals', orderBy: 'createdAt ASC'))
        .map(Goal.fromMap)
        .toList();
    smartTitles = (await _db.selectAll('smart_titles', orderBy: 'createdAt ASC'))
        .map(SmartTitle.fromMap)
        .toList();
    templates = (await _db.selectAll('templates', orderBy: 'createdAt ASC'))
        .map(TxTemplate.fromMap)
        .toList();
    scannerTemplates =
        (await _db.selectAll('scanner_templates', orderBy: 'createdAt ASC'))
            .map(ScannerTemplate.fromMap)
            .toList();
    activity = (await _db.selectAll('activity_log', orderBy: 'timestamp DESC'))
        .map(ActivityLog.fromMap)
        .toList();
    _upiAttempts.clear();
    for (final row in await _db.selectAll('upi_attempts')) {
      final attempt = UpiAttempt.fromMap(row);
      if (attempt.txId.isEmpty || attempt.uri.isEmpty) continue;
      _upiAttempts[attempt.txId] = attempt;
    }
    await _pruneUpiAttempts();
    unlocked = !settings.pinEnabled;
    initialized = true;
    await SecurityService.instance.setSecureScreen(settings.hideInRecents);
    notifyListeners();
    await autoPostDueRecurring();
  }

  Future<void> _persistSettings() async {
    await _prefs?.setString(kPrefsKey, jsonEncode(settings.toJson()));
  }

  Future<void> updateSettings(AppSettings next) async {
    if (next.hideInRecents != settings.hideInRecents) {
      SecurityService.instance.setSecureScreen(next.hideInRecents);
    }
    final retryWindowChanged = next.scanPayRetrySeconds != settings.scanPayRetrySeconds;
    settings = next;
    if (next.hiddenAccountIds.isEmpty) _secretsRevealed = false;
    Haptics.enabled = next.haptics;
    await _persistSettings();
    if (retryWindowChanged && initialized) await _pruneUpiAttempts();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Scan & pay
  // ---------------------------------------------------------------------------

  /// Non-archived, non-hidden accounts that can be picked for a UPI payment.
  /// Hidden savings stay out even while revealed for the session.
  List<Account> get scanPayAccounts => _allAccounts
      .where((a) => !a.archived && !settings.hiddenAccountIds.contains(a.id))
      .toList(growable: false);

  /// Categories that make sense for a scan-and-pay expense.
  List<Category> get scanPayCategories => categories
      .where((c) => !c.isIncome && c.id != kTransferCategory && c.id != kBalanceCategory)
      .toList(growable: false);

  /// Account preselected in the payment sheet. Null when the person chose
  /// "Ask every time" or no account exists yet.
  String? scanPayDefaultAccountId() => resolveScanPayAccountId(
        availableIds: scanPayAccounts.map((a) => a.id).toList(growable: false),
        mode: settings.scanPayAccountMode,
        preferred: settings.scanPayAccountId,
        remembered: settings.scanPayLastAccountId,
      );

  /// Category preselected in the payment sheet. Null when the person chose
  /// "Ask every time" or no category exists yet. When [payeeAddress] is given,
  /// a category remembered for that UPI ID wins over the global last-used one.
  String? scanPayDefaultCategoryId({String? payeeAddress}) => resolveScanPayCategoryId(
        availableIds: scanPayCategories.map((c) => c.id).toList(growable: false),
        mode: settings.scanPayCategoryMode,
        preferred: settings.scanPayCategoryId,
        remembered: settings.scanPayLastCategoryId,
        payeeRemembered: scanPayRememberedCategoryId(payeeAddress),
        fallbackId: kFallbackExpenseCategory,
      );

  /// Category last used for this UPI ID, if any.
  String? scanPayRememberedCategoryId(String? payeeAddress) {
    final key = upiMemoryKey(payeeAddress);
    if (key.isEmpty) return null;
    final id = settings.scanPayUpiCategories[key];
    return id == null || id.isEmpty ? null : id;
  }

  /// Title last used for this UPI ID, if any.
  String? scanPayRememberedTitle(String? payeeAddress) {
    final key = upiMemoryKey(payeeAddress);
    if (key.isEmpty) return null;
    final title = settings.scanPayUpiTitles[key];
    return title == null || title.trim().isEmpty ? null : title;
  }

  /// Remembers the account and category used for the latest confirmed UPI
  /// payment so "Last used" defaults stay useful.
  Future<void> rememberScanPayChoice(String accountId, String categoryId) async {
    if (settings.scanPayLastAccountId == accountId &&
        settings.scanPayLastCategoryId == categoryId) {
      return;
    }
    await updateSettings(settings.copyWith(
      scanPayLastAccountId: accountId,
      scanPayLastCategoryId: categoryId,
    ));
  }

  /// Remembers the category and title used for a UPI ID so the next payment
  /// to the same payee starts with them.
  Future<void> rememberScanPayPayee({
    required String payeeAddress,
    required String categoryId,
    required String title,
  }) async {
    final key = upiMemoryKey(payeeAddress);
    final cleanTitle = title.trim();
    if (key.isEmpty || cleanTitle.isEmpty) return;
    final categories = Map<String, String>.from(settings.scanPayUpiCategories);
    final titles = Map<String, String>.from(settings.scanPayUpiTitles);
    if (categories[key] == categoryId && titles[key] == cleanTitle) return;
    categories[key] = categoryId;
    titles[key] = cleanTitle;
    await updateSettings(settings.copyWith(
      scanPayUpiCategories: categories,
      scanPayUpiTitles: titles,
    ));
  }

  /// Clears the remembered account, category and per-payee memory without
  /// changing the default mode or fixed selections.
  Future<void> resetScanPayRemembered() async {
    await updateSettings(settings.copyWith(
      scanPayLastAccountId: null,
      scanPayLastCategoryId: null,
      scanPayUpiCategories: const {},
      scanPayUpiTitles: const {},
    ));
  }

  // ---------------------------------------------------------------------------
  // Scan & pay retry / cancel window
  // ---------------------------------------------------------------------------

  DateTime upiAttemptDeadline(UpiAttempt attempt) =>
      attempt.startedAt.add(Duration(seconds: settings.scanPayRetrySeconds));

  Duration upiAttemptRemaining(UpiAttempt attempt, {DateTime? now}) {
    final left = upiAttemptDeadline(attempt).difference(now ?? upiAttemptClock());
    return left.isNegative ? Duration.zero : left;
  }

  /// Active retry/cancel attempt for [txId], or null once its window expired
  /// or its transaction was deleted.
  UpiAttempt? upiAttemptFor(String txId) {
    final attempt = _upiAttempts[txId];
    if (attempt == null || txById(txId) == null) return null;
    if (upiAttemptRemaining(attempt) <= Duration.zero) return null;
    return attempt;
  }

  /// Remembers the UPI link used for a freshly recorded Scan & pay expense so
  /// it can be reopened from Activity while the retry window is open.
  Future<void> registerUpiAttempt({
    required String txId,
    required String uri,
    String? packageName,
    DateTime? startedAt,
  }) async {
    final attempt = UpiAttempt(
      txId: txId,
      uri: uri,
      packageName: packageName,
      startedAt: startedAt ?? upiAttemptClock(),
    );
    _upiAttempts[txId] = attempt;
    try {
      await _db.upsert('upi_attempts', attempt.toMap());
    } catch (_) {
      // Best-effort persistence; the in-memory copy still works this session.
    }
    notifyListeners();
  }

  /// Reopens the same UPI link in the same app without adding another expense,
  /// and restarts the retry window when the app opens.
  Future<UpiLaunchOutcome> retryUpiAttempt(
    String txId, {
    Future<UpiLaunchOutcome> Function(String uri, String? packageName)? launcher,
  }) async {
    final attempt = _upiAttempts[txId];
    if (attempt == null || txById(txId) == null) return UpiLaunchOutcome.failed;
    if (upiAttemptRemaining(attempt) <= Duration.zero) return UpiLaunchOutcome.failed;
    final open = launcher ??
        upiRetryLauncher ??
        (String uri, String? packageName) => UpiLauncher.openUpiPay(uri, packageName: packageName);
    final outcome = await open(attempt.uri, attempt.packageName);
    if (outcome != UpiLaunchOutcome.started) return outcome;
    final next = attempt.copyWith(startedAt: upiAttemptClock());
    _upiAttempts[txId] = next;
    try {
      await _db.upsert('upi_attempts', next.toMap());
    } catch (_) {
      // Best-effort persistence.
    }
    notifyListeners();
    return outcome;
  }

  /// Deletes an auto-recorded expense and ends its retry window. Keeps the
  /// usual undo snapshot so the row can be restored from the snackbar.
  Future<bool> cancelUpiAttempt(String txId) async {
    if (_upiAttempts.remove(txId) != null) {
      await _deleteUpiAttemptRow(txId);
    }
    if (txById(txId) == null) {
      notifyListeners();
      return false;
    }
    await deleteTransaction(txId);
    return true;
  }

  Future<void> _deleteUpiAttemptRow(String txId) async {
    try {
      await _db.deleteWhere('upi_attempts', 'txId = ?', [txId]);
    } catch (_) {
      // Database may not be open in lightweight tests.
    }
  }

  Future<void> _pruneUpiAttempts() async {
    final now = upiAttemptClock();
    final expired = <String>[];
    _upiAttempts.forEach((txId, attempt) {
      if (txById(txId) == null || upiAttemptRemaining(attempt, now: now) <= Duration.zero) {
        expired.add(txId);
      }
    });
    for (final txId in expired) {
      _upiAttempts.remove(txId);
      await _deleteUpiAttemptRow(txId);
    }
  }

  // ---------------------------------------------------------------------------
  // Hidden savings
  // ---------------------------------------------------------------------------

  bool checkPin(String pin) => settings.pinHash == null || hashPin(pin) == settings.pinHash;

  Future<void> revealHiddenAccounts() async {
    if (_secretsRevealed) return;
    _secretsRevealed = true;
    notifyListeners();
  }

  void hideHiddenAccounts() {
    if (!_secretsRevealed) return;
    _secretsRevealed = false;
    notifyListeners();
  }

  /// Marks or unmarks an account as hidden savings. Hidden accounts vanish
  /// from balances, activity, insights, budgets and pickers until revealed.
  Future<void> setAccountHidden(String accountId, bool hidden) async {
    if (_allAccounts.every((a) => a.id != accountId)) return;
    final next = settings.hiddenAccountIds.where((id) => id != accountId).toList();
    if (hidden) next.add(accountId);
    final validIds = _allAccounts.map((a) => a.id).toSet();
    final cleaned = next.where(validIds.contains).toList();
    if (cleaned.isEmpty) _secretsRevealed = false;
    await updateSettings(settings.copyWith(hiddenAccountIds: cleaned));
  }

  // ---------------------------------------------------------------------------
  // App lock
  // ---------------------------------------------------------------------------

  String hashPin(String pin) => sha256.convert(utf8.encode('monee::v1::$pin')).toString();

  Future<void> unlockApp() async {
    unlocked = true;
    Haptics.success();
    notifyListeners();
  }

  Future<void> lockApp() async {
    if (!settings.pinEnabled) return;
    unlocked = false;
    _secretsRevealed = false;
    notifyListeners();
  }

  Future<bool> verifyPin(String pin) async {
    if (settings.pinHash == null) return true;
    final ok = hashPin(pin) == settings.pinHash;
    if (ok) {
      await unlockApp();
    } else {
      Haptics.error();
    }
    return ok;
  }

  Future<void> setPin(String pin) async {
    await updateSettings(settings.copyWith(pinHash: hashPin(pin), pinEnabled: true));
  }

  Future<bool> disablePin(String currentPin) async {
    if (settings.pinHash != null && hashPin(currentPin) != settings.pinHash) return false;
    await updateSettings(settings.copyWith(pinHash: null, pinEnabled: false, biometricEnabled: false));
    unlocked = true;
    return true;
  }

  // ---------------------------------------------------------------------------
  // Formatting & currency
  // ---------------------------------------------------------------------------

  // Building an intl formatter parses a pattern and allocates symbol tables,
  // which is far too slow to repeat for every amount on every list row. All
  // formatters are built once per pattern/currency and reused.
  static final Map<String, DateFormat> _dateFormats = {};
  static final Map<String, NumberFormat> _moneyFormats = {};
  static final Map<String, NumberFormat> _compactFormats = {};

  static DateFormat _date(String pattern) =>
      _dateFormats.putIfAbsent(pattern, () => DateFormat(pattern));

  static NumberFormat _money(String code, int digits) => _moneyFormats.putIfAbsent('$code|$digits', () {
        return NumberFormat.currency(symbol: currencySymbol(code), decimalDigits: digits);
      });

  static NumberFormat _compact(String code) => _compactFormats.putIfAbsent(code, () {
        return NumberFormat.compactCurrency(symbol: currencySymbol(code), decimalDigits: 1);
      });

  String formatDate(DateTime date) => _date(settings.dateFormat).format(date);

  String formatDateSample(String pattern) => _date(pattern).format(DateTime(2026, 12, 31));
  String formatDateShort(DateTime date) => _date('MMM d').format(date);

  String formatDateLong(DateTime date) => _date('EEE, MMM d, yyyy').format(date);

  String formatMonthYear(DateTime date) => _date('MMMM yyyy').format(date);

  String formatWeekday(DateTime date) => _date('EEE').format(date);

  String formatTime(DateTime date) => _date('h:mm a').format(date);

  String formatStamp(DateTime date) => _date('yyyyMMdd-HHmm').format(date);

  String money(double amount, {String? currency, bool decimals = true}) {
    if (settings.hideAmounts) return '••••';
    final code = currency ?? settings.baseCurrency;
    final zeroDecimal = code == 'JPY' || code == 'KRW' || code == 'VND' || code == 'IDR';
    return _money(code, decimals ? (zeroDecimal ? 0 : 2) : 0).format(amount);
  }

  String signedMoney(double amount, {String? currency}) {
    if (settings.hideAmounts) return '••••';
    final text = money(amount.abs(), currency: currency);
    if (amount < 0) return '-$text';
    if (amount > 0) return '+$text';
    return text;
  }

  String compactMoney(double amount, {String? currency}) {
    if (settings.hideAmounts) return '••••';
    final code = currency ?? settings.baseCurrency;
    return _compact(code).format(amount);
  }

  double rateOf(String code) => settings.rates[code] ?? kFallbackRates[code] ?? 1.0;

  double convert(double amount, String from, String to) {
    if (from == to) return amount;
    final fromRate = rateOf(from);
    final toRate = rateOf(to);
    if (fromRate == 0) return amount;
    return amount / fromRate * toRate;
  }

  double toBase(double amount, String from) => convert(amount, from, settings.baseCurrency);

  Future<bool> refreshRates() async {
    try {
      final response = await http.get(
        Uri.parse('https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@latest/v1/currencies/usd.min.json'),
      );
      if (response.statusCode != 200) return false;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final usd = data['usd'];
      if (usd is! Map) return false;
      final rates = <String, double>{'USD': 1.0};
      usd.forEach((key, value) {
        if (value is num) rates[key.toString().toUpperCase()] = value.toDouble();
      });
      settings = settings.copyWith(
        rates: rates,
        ratesUpdated: DateTime.now().toIso8601String(),
      );
      await _persistSettings();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // Accounts
  // ---------------------------------------------------------------------------

  Account? _findAccount(String? id) {
    if (id == null) return null;
    for (final account in _allAccounts) {
      if (account.id == id) return account;
    }
    return null;
  }

  /// Looks up an account visible to the current UI state. Hidden savings
  /// return null while masked so stray references cannot show their name,
  /// currency or balance.
  Account? accountById(String? id) {
    final account = _findAccount(id);
    if (account == null) return null;
    if (!_secretsRevealed && settings.hiddenAccountIds.contains(account.id)) return null;
    return account;
  }

  String accountName(String? id) {
    final account = _findAccount(id);
    if (account == null) return 'No account';
    if (!_secretsRevealed && settings.hiddenAccountIds.contains(account.id)) return 'Hidden savings';
    return account.name;
  }

  double accountBalance(String accountId) {
    final account = _findAccount(accountId);
    if (account == null) return 0;
    var balance = account.initialBalance;
    for (final tx in _allTransactions) {
      if (tx.isPaid && tx.accountId == accountId) balance += tx.amount;
    }
    return balance;
  }

  double get totalBalanceBase {
    var total = 0.0;
    for (final account in accounts) {
      if (account.archived) continue;
      total += toBase(accountBalance(account.id), account.currency);
    }
    return total;
  }

  List<Account> _homeAccounts(List<String>? selected) {
    return accounts
        .where((a) => !a.archived && (selected == null || selected.contains(a.id)))
        .toList(growable: false);
  }

  /// Accounts counted in the Home total balance. Null selection means every
  /// non-archived, non-hidden account.
  List<Account> get homeTotalAccounts => _homeAccounts(settings.homeTotalAccountIds);

  /// Accounts shown in Home's horizontally scrolling balance strip.
  List<Account> get homeStripAccounts => _homeAccounts(settings.homeStripAccountIds);

  /// Total balance shown on Home, honoring the chosen accounts only.
  double get homeTotalBalanceBase {
    var total = 0.0;
    for (final account in homeTotalAccounts) {
      total += toBase(accountBalance(account.id), account.currency);
    }
    return total;
  }

  Future<Category> _ensureBalanceCategory() async {
    final existing = categoryById(kBalanceCategory);
    if (existing != null) return existing;
    final now = DateTime.now();
    final category = Category(
      id: kBalanceCategory,
      name: 'Balance correction',
      color: 0xFF94A3B8,
      icon: 'balance',
      isIncome: false,
      parentId: null,
      sortOrder: categories.isEmpty ? 0 : categories.map((c) => c.sortOrder).reduce((a, b) => a > b ? a : b) + 1,
      createdAt: now,
    );
    categories.add(category);
    await _db.upsert('categories', category.toMap());
    return category;
  }

  /// Reconciles an account to [newBalance] by posting one paid "Balance
  /// correction" adjustment for the difference. The account's starting balance
  /// and past transactions stay untouched. Returns null when the ledger
  /// already matches [newBalance].
  Future<Tx?> correctAccountBalance(
    String accountId,
    double newBalance, {
    String note = '',
    DateTime? date,
  }) async {
    final account = _findAccount(accountId);
    if (account == null || !newBalance.isFinite) return null;
    final current = accountBalance(accountId);
    final diff = double.parse((newBalance - current).toStringAsFixed(2));
    if (diff.abs() < 0.005) return null;
    await _ensureBalanceCategory();
    final now = DateTime.now();
    final when = date ?? now;
    final trimmedNote = note.trim();
    final tx = Tx(
      id: newId(),
      title: 'Balance correction',
      amount: diff,
      categoryId: kBalanceCategory,
      accountId: accountId,
      note: trimmedNote.isEmpty
          ? 'Adjusted ${account.name} to ${newBalance.toStringAsFixed(2)} ${account.currency}'
          : trimmedNote,
      date: when,
      createdAt: now,
      updatedAt: now,
      isPaid: true,
      type: diff >= 0 ? TxType.income : TxType.expense,
      recurrence: Recurrence.none,
      interval: 1,
      goalContribution: false,
    );
    await saveTransaction(tx);
    return tx;
  }

  Future<void> saveAccount(Account account) async {
    final existing = _allAccounts.indexWhere((a) => a.id == account.id);
    if (existing >= 0) {
      _allAccounts[existing] = account;
    } else {
      _allAccounts.add(account);
    }
    _allAccounts.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    await _db.upsert('accounts', account.toMap());
    _log('update', 'account', account.id, 'Saved account "${account.name}"');
    notifyListeners();
  }

  Future<bool> deleteAccount(String accountId) async {
    if (_allAccounts.length <= 1) return false;
    final fallback = _allAccounts.firstWhere((a) => a.id != accountId);
    for (var i = 0; i < _allTransactions.length; i++) {
      final tx = _allTransactions[i];
      if (tx.accountId == accountId) {
        final moved = tx.copyWith(accountId: fallback.id);
        _allTransactions[i] = moved;
        await _db.upsert('transactions', moved.toMap());
      }
    }
    for (var i = 0; i < budgets.length; i++) {
      if (budgets[i].accountId == accountId) {
        budgets[i] = budgets[i].copyWith(accountId: null);
        await _db.upsert('budgets', budgets[i].toMap());
      }
    }
    _allAccounts.removeWhere((a) => a.id == accountId);
    await _db.deleteById('accounts', accountId);
    final hiddenRemaining = settings.hiddenAccountIds.where((id) => id != accountId).toList();
    final totalIds = settings.homeTotalAccountIds?.where((id) => id != accountId).toList();
    final stripIds = settings.homeStripAccountIds?.where((id) => id != accountId).toList();
    if (hiddenRemaining.length != settings.hiddenAccountIds.length ||
        settings.homeTotalAccountIds != null ||
        settings.homeStripAccountIds != null) {
      settings = settings.copyWith(
        hiddenAccountIds: hiddenRemaining,
        homeTotalAccountIds: totalIds,
        homeStripAccountIds: stripIds,
      );
      if (hiddenRemaining.isEmpty) _secretsRevealed = false;
      await _persistSettings();
    }
    _log('delete', 'account', accountId, 'Deleted account and moved its transactions');
    notifyListeners();
    return true;
  }

  Future<void> addTransfer({
    required String fromId,
    required String toId,
    required double amount,
    DateTime? date,
    String note = '',
  }) async {
    final from = _findAccount(fromId);
    final to = _findAccount(toId);
    if (from == null || to == null || fromId == toId || amount <= 0) return;
    final when = date ?? DateTime.now();
    final received = convert(amount, from.currency, to.currency);
    final outId = newId();
    final inId = newId();
    final outTx = Tx(
      id: outId,
      title: 'Transfer to ${to.name}',
      amount: -amount.abs(),
      categoryId: kTransferCategory,
      accountId: from.id,
      note: note,
      date: when,
      createdAt: when,
      updatedAt: when,
      isPaid: true,
      type: TxType.transfer,
      recurrence: Recurrence.none,
      interval: 1,
      goalContribution: false,
      linkedId: inId,
    );
    final inTx = Tx(
      id: inId,
      title: 'Transfer from ${from.name}',
      amount: received.abs(),
      categoryId: kTransferCategory,
      accountId: to.id,
      note: note,
      date: when,
      createdAt: when,
      updatedAt: when,
      isPaid: true,
      type: TxType.transfer,
      recurrence: Recurrence.none,
      interval: 1,
      goalContribution: false,
      linkedId: outId,
    );
    await saveTransaction(outTx, log: false);
    await saveTransaction(inTx, log: false);
    _log('create', 'transfer', outId, 'Transferred ${money(amount, currency: from.currency)} from ${from.name} to ${to.name}');
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Categories
  // ---------------------------------------------------------------------------

  Category? categoryById(String? id) {
    if (id == null) return null;
    for (final category in categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  String categoryName(String? id) {
    final c = categoryById(id);
    if (c == null) return 'Uncategorized';
    if (c.parentId != null) {
      final parent = categoryById(c.parentId);
      if (parent != null) return '${parent.name} · ${c.name}';
    }
    return c.name;
  }

  int categoryColorInt(String? id) => categoryById(id)?.color ?? 0xFF94A3B8;

  String categoryIconName(String? id) => categoryById(id)?.icon ?? 'category';

  String topCategoryId(String categoryId) {
    final c = categoryById(categoryId);
    if (c != null && c.parentId != null) return c.parentId!;
    return categoryId;
  }

  List<Category> get mainExpenseCategories => categories
      .where((c) => c.parentId == null && !c.isIncome && c.id != kTransferCategory && c.id != kBalanceCategory)
      .toList();

  List<Category> get mainIncomeCategories =>
      categories.where((c) => c.parentId == null && c.isIncome).toList();

  List<Category> subCategoriesOf(String parentId) =>
      categories.where((c) => c.parentId == parentId).toList();

  Future<void> saveCategory(Category category) async {
    final index = categories.indexWhere((c) => c.id == category.id);
    if (index >= 0) {
      categories[index] = category;
    } else {
      categories.add(category);
    }
    categories.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    await _db.upsert('categories', category.toMap());
    _log('update', 'category', category.id, 'Saved category "${category.name}"');
    notifyListeners();
  }

  Future<void> deleteCategory(String categoryId) async {
    if (categoryId == kFallbackExpenseCategory || categoryId == kFallbackIncomeCategory) {
      return;
    }
    final removed = categoryById(categoryId);
    final fallback = removed?.isIncome == true ? kFallbackIncomeCategory : kFallbackExpenseCategory;
    for (final child in categories.where((c) => c.parentId == categoryId).toList()) {
      final updated = child.copyWith(parentId: null);
      await saveCategory(updated);
    }
    for (var i = 0; i < _allTransactions.length; i++) {
      final tx = _allTransactions[i];
      if (tx.categoryId == categoryId) {
        final moved = tx.copyWith(categoryId: fallback);
        _allTransactions[i] = moved;
        await _db.upsert('transactions', moved.toMap());
      }
    }
    for (var i = 0; i < budgets.length; i++) {
      final budget = budgets[i];
      if (budget.categoryIds.contains(categoryId)) {
        final next = budget.categoryIds.where((id) => id != categoryId).toList();
        budgets[i] = budget.copyWith(categoryIds: next);
        await _db.upsert('budgets', budgets[i].toMap());
      }
    }
    smartTitles.removeWhere((t) => t.categoryId == categoryId);
    await _db.deleteWhere('smart_titles', 'categoryId = ?', [categoryId]);
    categories.removeWhere((c) => c.id == categoryId);
    await _db.deleteById('categories', categoryId);
    _log('delete', 'category', categoryId, 'Deleted category "${removed?.name ?? ''}"');
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Transactions
  // ---------------------------------------------------------------------------

  Tx? txById(String? id) {
    if (id == null) return null;
    for (final tx in _allTransactions) {
      if (tx.id == id) return tx;
    }
    return null;
  }

  void _sortTransactions() {
    _allTransactions.sort((a, b) => b.date.compareTo(a.date));
  }

  Future<void> saveTransaction(Tx tx, {bool log = true}) async {
    final existing = _allTransactions.indexWhere((t) => t.id == tx.id);
    if (existing >= 0) {
      _allTransactions[existing] = tx;
    } else {
      _allTransactions.add(tx);
    }
    _sortTransactions();
    await _db.upsert('transactions', tx.toMap());
    if (log) {
      _log('update', 'transaction', tx.id, 'Saved "${tx.title}"');
    }
    notifyListeners();
  }

  Future<void> deleteTransaction(String id, {bool log = true}) async {
    final tx = txById(id);
    if (tx == null) return;
    _undoTx = tx.toMap();
    _undoLabel = tx.title;
    _allTransactions.removeWhere((t) => t.id == id);
    await _db.deleteById('transactions', id);
    if (_upiAttempts.remove(id) != null) await _deleteUpiAttemptRow(id);
    if (tx.linkedId != null) {
      final partner = txById(tx.linkedId);
      if (partner != null) {
        _allTransactions.removeWhere((t) => t.id == partner.id);
        await _db.deleteById('transactions', partner.id);
        if (_upiAttempts.remove(partner.id) != null) {
          await _deleteUpiAttemptRow(partner.id);
        }
      }
    }
    if (log) {
      _log('delete', 'transaction', tx.id, 'Deleted "${tx.title}"');
    }
    notifyListeners();
  }

  Future<void> undoDeleteTransaction() async {
    final snapshot = _undoTx;
    if (snapshot == null) return;
    final tx = Tx.fromMap(Map<String, dynamic>.from(snapshot));
    _undoTx = null;
    _undoLabel = null;
    _allTransactions.add(tx);
    _sortTransactions();
    await _db.upsert('transactions', tx.toMap());
    _log('create', 'transaction', tx.id, 'Restored "${tx.title}"');
    notifyListeners();
  }

  DateTime advanceDate(DateTime date, Recurrence recurrence, int interval) {
    final safeInterval = interval < 1 ? 1 : interval;
    switch (recurrence) {
      case Recurrence.none:
        return date;
      case Recurrence.daily:
        return DateTime(date.year, date.month, date.day + safeInterval, date.hour, date.minute);
      case Recurrence.weekly:
        return DateTime(date.year, date.month, date.day + 7 * safeInterval, date.hour, date.minute);
      case Recurrence.monthly:
        return _addMonths(date, safeInterval);
      case Recurrence.yearly:
        return _addMonths(date, 12 * safeInterval);
    }
  }

  DateTime _addMonths(DateTime date, int months) {
    final targetMonthIndex = date.month - 1 + months;
    final year = date.year + (targetMonthIndex ~/ 12);
    final month = (targetMonthIndex % 12) + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    final day = date.day > lastDay ? lastDay : date.day;
    return DateTime(year, month, day, date.hour, date.minute);
  }

  Future<void> togglePaid(String id) async {
    final tx = txById(id);
    if (tx == null) return;
    final now = DateTime.now();
    if (!tx.isPaid) {
      final paid = tx.copyWith(isPaid: true, updatedAt: now);
      await saveTransaction(paid, log: false);
      _log('update', 'transaction', tx.id, 'Marked "${tx.title}" as paid');
      final repeats = tx.type == TxType.subscription ||
          tx.type == TxType.repetitive ||
          tx.type == TxType.upcoming && tx.recurrence != Recurrence.none;
      if (repeats && tx.recurrence != Recurrence.none) {
        final nextDate = advanceDate(tx.date, tx.recurrence, tx.interval);
        final withinEnd = tx.endDate == null || nextDate.isBefore(tx.endDate!) || nextDate.isAtSameMomentAs(tx.endDate!);
        if (withinEnd) {
          final next = tx.copyWith(
            id: newId(),
            date: nextDate,
            isPaid: false,
            createdAt: now,
            updatedAt: now,
            photoPath: null,
          );
          await saveTransaction(next, log: false);
        }
      }
      notifyListeners();
    } else {
      await saveTransaction(tx.copyWith(isPaid: false, updatedAt: now), log: false);
      _log('update', 'transaction', tx.id, 'Marked "${tx.title}" as unpaid');
      notifyListeners();
    }
  }

  bool _isDueRecurring(Tx tx, DateTime today) {
    if (tx.isPaid || tx.amount == 0 || tx.recurrence == Recurrence.none) return false;
    final repeats = tx.type == TxType.subscription || tx.type == TxType.repetitive || tx.type == TxType.upcoming;
    if (!repeats) return false;
    if (tx.endDate != null && dateOnly(tx.date).isAfter(tx.endDate!)) return false;
    return !dateOnly(tx.date).isAfter(today);
  }

  /// How many recurring entries are due now and waiting to be posted.
  int get dueRecurringCount {
    final today = dateOnly(DateTime.now());
    return transactions.where((tx) => _isDueRecurring(tx, today)).length;
  }

  /// Posts every due recurring item automatically (when enabled in settings)
  /// and returns how many entries were posted. Overdue daily/weekly chains are
  /// caught up in order, capped to avoid runaway loops on bad data. Pass
  /// [force] to post even when auto-posting is turned off.
  Future<int> autoPostDueRecurring({bool force = false}) async {
    if ((!settings.autoPostRecurring && !force) || !initialized) return 0;
    _servicesPaused = true;
    var posted = 0;
    try {
      final today = dateOnly(DateTime.now());
      for (var pass = 0; pass < 60; pass++) {
        Tx? due;
        for (final tx in transactions) {
          if (!_isDueRecurring(tx, today)) continue;
          if (due == null || tx.date.isBefore(due.date)) due = tx;
        }
        if (due == null) break;
        await togglePaid(due.id);
        posted++;
      }
    } finally {
      _servicesPaused = false;
    }
    if (posted > 0) {
      _log('update', 'transaction', '', 'Auto-posted $posted recurring item${posted == 1 ? '' : 's'}');
      notifyListeners();
    }
    return posted;
  }

  // ---------------------------------------------------------------------------
  // Safe to spend & cash-flow forecast
  // ---------------------------------------------------------------------------

  bool get hasActiveBudgets {
    final now = DateTime.now();
    for (final b in budgets) {
      if (b.archived) continue;
      final range = budgetRange(b, now);
      if (!now.isBefore(range.start) && now.isBefore(range.end)) return true;
    }
    return false;
  }

  int _daysLeftInRange(DateTimeRange range, DateTime today) =>
      daysLeftInPeriod(start: range.start, end: range.end, today: today);

  /// Unpaid expenses that match [budget] and fall from [start] (inclusive)
  /// up to [end] (exclusive). Uses the same matching rules as spent, but for
  /// entries that have not been paid yet.
  double _unpaidBillsForBudget(Budget budget, DateTime start, DateTime end) {
    var total = 0.0;
    for (final tx in transactions) {
      if (tx.isPaid || tx.excludeFromBudget || tx.amount >= 0) continue;
      if (tx.categoryId == kBalanceCategory || tx.categoryId == kTransferCategory) continue;
      if (tx.type == TxType.transfer || tx.type == TxType.credit || tx.type == TxType.debt) continue;
      if (budget.accountId != null && tx.accountId != budget.accountId) continue;
      if (budget.categoryIds.isNotEmpty) {
        final top = topCategoryId(tx.categoryId);
        if (!budget.categoryIds.contains(tx.categoryId) && !budget.categoryIds.contains(top)) continue;
      }
      final day = dateOnly(tx.date);
      if (day.isBefore(start) || !day.isBefore(end)) continue;
      total += -tx.amount;
    }
    return total;
  }

  /// One allowance per active budget, calculated against that budget's own
  /// current period (weekly budgets use days left in the week and bills due
  /// before the week ends, monthly budgets use the month, and so on).
  List<BudgetAllowance> get safeToSpendBreakdown {
    final now = DateTime.now();
    final today = dateOnly(now);
    final entries = <BudgetAllowance>[];
    for (final b in budgets) {
      if (b.archived) continue;
      final range = budgetRange(b, now);
      if (now.isBefore(range.start) || !now.isBefore(range.end)) continue;
      final left = budgetEffectiveAmount(b, now) - budgetSpent(b, now);
      entries.add(
        computeBudgetAllowance(
          budgetId: b.id,
          name: b.name,
          period: b.period,
          budgetRemaining: left,
          billsDue: _unpaidBillsForBudget(b, today, range.end),
          daysLeft: _daysLeftInRange(range, today),
        ),
      );
    }
    return entries;
  }

  /// Total money left across every active budget for its current period.
  double get budgetRemainingThisPeriod {
    var remaining = 0.0;
    for (final entry in safeToSpendBreakdown) {
      remaining += entry.available;
    }
    return remaining;
  }

  /// Bills reserved inside each active budget's current period, summed over
  /// the budgets that will pay them.
  double get upcomingBillsInBudgetPeriods {
    var total = 0.0;
    for (final entry in safeToSpendBreakdown) {
      total += entry.billsDue;
    }
    return total;
  }

  int get daysLeftInMonth {
    final now = DateTime.now();
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    return lastDay - now.day + 1;
  }

  /// Unpaid bills still due from today through the end of this month, in the
  /// base currency.
  double get upcomingUnpaidBeforeMonthEnd {
    final now = DateTime.now();
    final today = dateOnly(now);
    final end = DateTime(now.year, now.month + 1, 1);
    var total = 0.0;
    for (final tx in transactions) {
      if (tx.isPaid || tx.amount >= 0) continue;
      if (tx.type == TxType.transfer || tx.categoryId == kTransferCategory || tx.categoryId == kBalanceCategory) continue;
      final day = dateOnly(tx.date);
      if (day.isBefore(today) || !day.isBefore(end)) continue;
      final currency = accountById(tx.accountId)?.currency ?? settings.baseCurrency;
      total += -toBase(tx.amount, currency);
    }
    return total;
  }

  /// What can be spent per remaining day without breaking budgets. Every
  /// active budget contributes its own daily allowance for its own period,
  /// after reserving unpaid bills due before that period ends.
  double get safeToSpendToday => totalDailyAllowance(safeToSpendBreakdown);

  /// Scheduled outflows/inflows for the next [days] days: unpaid entries plus
  /// projected occurrences of recurring transactions.
  List<CashFlowItem> forecastItems(int days) {
    final now = DateTime.now();
    final today = dateOnly(now);
    final end = today.add(Duration(days: days));
    final items = <CashFlowItem>[];
    final seen = <String>{};

    String keyFor(Tx tx, DateTime day) =>
        '${tx.title}|${tx.accountId}|${tx.amount.toStringAsFixed(2)}|${day.year}-${day.month}-${day.day}';

    for (final tx in transactions) {
      if (tx.isPaid || tx.amount == 0) continue;
      if (tx.type == TxType.transfer || tx.categoryId == kTransferCategory || tx.categoryId == kBalanceCategory) continue;
      final day = dateOnly(tx.date);
      if (day.isBefore(today) || !day.isBefore(end)) continue;
      if (!seen.add(keyFor(tx, day))) continue;
      final currency = accountById(tx.accountId)?.currency ?? settings.baseCurrency;
      items.add(CashFlowItem(date: day, amount: toBase(tx.amount, currency), label: tx.title));
    }

    for (final tx in transactions) {
      if (!tx.isPaid || tx.recurrence == Recurrence.none || tx.amount == 0) continue;
      if (tx.type == TxType.transfer) continue;
      final repeats = tx.type == TxType.subscription || tx.type == TxType.repetitive || tx.type == TxType.upcoming;
      if (!repeats) continue;
      var next = advanceDate(tx.date, tx.recurrence, tx.interval);
      var guard = 0;
      while (next.isBefore(today) && guard < 5000) {
        next = advanceDate(next, tx.recurrence, tx.interval);
        guard++;
      }
      var count = 0;
      while (next.isBefore(end) && count < 48) {
        if (tx.endDate != null && next.isAfter(tx.endDate!)) break;
        final day = dateOnly(next);
        if (seen.add(keyFor(tx, day))) {
          final currency = accountById(tx.accountId)?.currency ?? settings.baseCurrency;
          items.add(CashFlowItem(date: day, amount: toBase(tx.amount, currency), label: tx.title));
        }
        next = advanceDate(next, tx.recurrence, tx.interval);
        count++;
      }
    }

    items.sort((a, b) => a.date.compareTo(b.date));
    return items;
  }

  /// Balance today followed by the projected balance at the end of each of
  /// the next [days] days.
  List<double> forecastBalances(int days) => buildForecastBalances(
        startingBalance: totalBalanceBase,
        today: DateTime.now(),
        days: days,
        items: forecastItems(days),
      );

  String suggestCategoryId(String title) {
    final query = title.trim().toLowerCase();
    if (query.isEmpty) return '';
    for (final rule in smartTitles) {
      if (!rule.exactMatch) continue;
      if (rule.title.trim().toLowerCase() == query && categoryById(rule.categoryId) != null) {
        return rule.categoryId;
      }
    }
    for (final rule in smartTitles) {
      if (rule.exactMatch) continue;
      final key = rule.title.trim().toLowerCase();
      if (key.isNotEmpty && query.contains(key) && categoryById(rule.categoryId) != null) {
        return rule.categoryId;
      }
    }
    return '';
  }

  Future<String> persistPhoto(String sourcePath, String forId) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(dir.path, 'monee_photos'));
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    final ext = p.extension(sourcePath);
    final dest = p.join(folder.path, '$forId${ext.isEmpty ? '.jpg' : ext}');
    await File(sourcePath).copy(dest);
    return dest;
  }

  double incomeIn(DateTime start, DateTime end, {String? accountId}) {
    var total = 0.0;
    for (final tx in transactions) {
      if (!tx.isPaid) continue;
      if (tx.type == TxType.transfer || tx.categoryId == kBalanceCategory) continue;
      if (tx.amount <= 0) continue;
      if (tx.date.isBefore(start) || !tx.date.isBefore(end)) continue;
      if (accountId != null && tx.accountId != accountId) continue;
      total += tx.amount;
    }
    return total;
  }

  double expenseIn(DateTime start, DateTime end, {String? accountId}) {
    var total = 0.0;
    for (final tx in transactions) {
      if (!tx.isPaid) continue;
      if (tx.type == TxType.transfer || tx.categoryId == kBalanceCategory) continue;
      if (tx.amount >= 0) continue;
      if (tx.date.isBefore(start) || !tx.date.isBefore(end)) continue;
      if (accountId != null && tx.accountId != accountId) continue;
      total += -tx.amount;
    }
    return total;
  }

  List<Tx> txsInRange(DateTime start, DateTime end, {bool paidOnly = true}) {
    return transactions.where((tx) {
      if (paidOnly && !tx.isPaid) return false;
      return !tx.date.isBefore(start) && tx.date.isBefore(end);
    }).toList();
  }

  // ---------------------------------------------------------------------------
  // Budgets
  // ---------------------------------------------------------------------------

  DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  DateTimeRange budgetRange(Budget budget, DateTime anchor) {
    final day = dateOnly(anchor);
    switch (budget.period) {
      case BudgetPeriod.daily:
        return DateTimeRange(start: day, end: day.add(const Duration(days: 1)));
      case BudgetPeriod.weekly:
        final offset = (day.weekday - settings.firstDayOfWeek) % 7;
        final start = day.subtract(Duration(days: offset));
        return DateTimeRange(start: start, end: start.add(const Duration(days: 7)));
      case BudgetPeriod.monthly:
        return DateTimeRange(
          start: DateTime(anchor.year, anchor.month, 1),
          end: DateTime(anchor.year, anchor.month + 1, 1),
        );
      case BudgetPeriod.yearly:
        return DateTimeRange(
          start: DateTime(anchor.year, 1, 1),
          end: DateTime(anchor.year + 1, 1, 1),
        );
      case BudgetPeriod.custom:
        final start = dateOnly(budget.startDate);
        final end = budget.endDate != null
            ? dateOnly(budget.endDate!).add(const Duration(days: 1))
            : start.add(const Duration(days: 30));
        return DateTimeRange(start: start, end: end.isAfter(start) ? end : start.add(const Duration(days: 1)));
    }
  }

  DateTime shiftPeriod(Budget budget, DateTime anchor, int delta) {
    final day = dateOnly(anchor);
    switch (budget.period) {
      case BudgetPeriod.daily:
        return day.add(Duration(days: delta));
      case BudgetPeriod.weekly:
        return day.add(Duration(days: 7 * delta));
      case BudgetPeriod.monthly:
        return DateTime(anchor.year, anchor.month + delta, 1);
      case BudgetPeriod.yearly:
        return DateTime(anchor.year + delta, anchor.month, 1);
      case BudgetPeriod.custom:
        return day.add(Duration(days: 30 * delta));
    }
  }

  bool _txMatchesBudget(Tx tx, Budget budget) {
    if (!tx.isPaid) return false;
    if (tx.excludeFromBudget) return false;
    if (tx.categoryId == kBalanceCategory) return false;
    if (tx.amount >= 0) return false;
    if (tx.type == TxType.transfer || tx.type == TxType.credit || tx.type == TxType.debt) return false;
    if (budget.accountId != null && tx.accountId != budget.accountId) return false;
    if (budget.categoryIds.isNotEmpty) {
      final top = topCategoryId(tx.categoryId);
      if (!budget.categoryIds.contains(tx.categoryId) && !budget.categoryIds.contains(top)) {
        return false;
      }
    }
    return true;
  }

  List<Tx> budgetTransactions(Budget budget, DateTime anchor, {String? categoryId}) {
    final range = budgetRange(budget, anchor);
    return transactions.where((tx) {
      if (!_txMatchesBudget(tx, budget)) return false;
      if (tx.date.isBefore(range.start) || !tx.date.isBefore(range.end)) return false;
      if (categoryId != null && topCategoryId(tx.categoryId) != categoryId) return false;
      return true;
    }).toList();
  }

  double budgetSpent(Budget budget, DateTime anchor, {String? categoryId}) {
    var total = 0.0;
    for (final tx in budgetTransactions(budget, anchor, categoryId: categoryId)) {
      total += -tx.amount;
    }
    return total;
  }

  double budgetSpentTotalInRange(Budget budget, DateTime start, DateTime end) {
    var total = 0.0;
    for (final tx in transactions) {
      if (!_txMatchesBudget(tx, budget)) continue;
      if (tx.date.isBefore(start) || !tx.date.isBefore(end)) continue;
      total += -tx.amount;
    }
    return total;
  }

  /// Budget limit for [anchor], including positive rollover from earlier
  /// periods when the budget has rollover enabled.
  double budgetEffectiveAmount(Budget budget, DateTime anchor, {int depth = 0}) {
    if (!budget.rollover || depth >= 11 || budget.period == BudgetPeriod.custom) {
      return budget.amount;
    }
    final prevAnchor = shiftPeriod(budget, anchor, -1);
    final prevRange = budgetRange(budget, prevAnchor);
    if (prevRange.start.isBefore(dateOnly(budget.startDate))) return budget.amount;
    final prevSpent = budgetSpentTotalInRange(budget, prevRange.start, prevRange.end);
    final prevAmount = budgetEffectiveAmount(budget, prevAnchor, depth: depth + 1);
    final leftover = prevAmount - prevSpent;
    return budget.amount + (leftover > 0 ? leftover : 0);
  }

  Future<void> saveBudget(Budget budget) async {
    final index = budgets.indexWhere((b) => b.id == budget.id);
    if (index >= 0) {
      budgets[index] = budget;
    } else {
      budgets.add(budget);
    }
    await _db.upsert('budgets', budget.toMap());
    _log('update', 'budget', budget.id, 'Saved budget "${budget.name}"');
    notifyListeners();
  }

  Future<void> deleteBudget(String id) async {
    budgets.removeWhere((b) => b.id == id);
    await _db.deleteById('budgets', id);
    _log('delete', 'budget', id, 'Deleted a budget');
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Goals
  // ---------------------------------------------------------------------------

  Goal? goalById(String? id) {
    if (id == null) return null;
    for (final goal in goals) {
      if (goal.id == id) return goal;
    }
    return null;
  }

  List<Tx> goalTx(String goalId) =>
      transactions.where((tx) => tx.goalId == goalId).toList();

  double goalProgress(Goal goal) {
    var total = 0.0;
    for (final tx in transactions) {
      if (tx.goalId != goal.id) continue;
      total += tx.goalContribution ? tx.amount.abs() : -tx.amount.abs();
    }
    return total < 0 ? 0 : total;
  }

  Future<void> saveGoal(Goal goal) async {
    final index = goals.indexWhere((g) => g.id == goal.id);
    if (index >= 0) {
      goals[index] = goal;
    } else {
      goals.add(goal);
    }
    await _db.upsert('goals', goal.toMap());
    _log('update', 'goal', goal.id, 'Saved goal "${goal.name}"');
    notifyListeners();
  }

  Future<void> deleteGoal(String id) async {
    goals.removeWhere((g) => g.id == id);
    await _db.deleteById('goals', id);
    for (var i = 0; i < _allTransactions.length; i++) {
      if (_allTransactions[i].goalId == id) {
        _allTransactions[i] = _allTransactions[i].copyWith(goalId: null);
        await _db.upsert('transactions', _allTransactions[i].toMap());
      }
    }
    _log('delete', 'goal', id, 'Deleted a goal');
    notifyListeners();
  }

  Future<void> addGoalEntry(
    Goal goal, {
    required double amount,
    required bool add,
    String? accountId,
    String note = '',
    DateTime? date,
  }) async {
    if (amount <= 0) return;
    final account = _findAccount(accountId) ?? (accounts.isNotEmpty ? accounts.first : null);
    if (account == null) return;
    final when = date ?? DateTime.now();
    final title = '${goal.name} · ${add ? goal.type.addLabel : goal.type.withdrawLabel}';
    final tx = Tx(
      id: newId(),
      title: title,
      amount: add ? -amount.abs() : amount.abs(),
      categoryId: goal.type == GoalType.savings ? kSavingsCategory : kDebtCategory,
      accountId: account.id,
      note: note,
      date: when,
      createdAt: when,
      updatedAt: when,
      isPaid: true,
      type: add ? TxType.expense : TxType.income,
      recurrence: Recurrence.none,
      interval: 1,
      goalId: goal.id,
      goalContribution: add,
    );
    await saveTransaction(tx, log: false);
    _log('create', 'goal', goal.id, '${add ? 'Added' : 'Withdrew'} ${money(amount, currency: account.currency)} ${add ? 'to' : 'from'} "${goal.name}"');
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Smart titles, templates, scanner templates, activity
  // ---------------------------------------------------------------------------

  Future<void> saveSmartTitle(SmartTitle rule) async {
    final index = smartTitles.indexWhere((t) => t.id == rule.id);
    if (index >= 0) {
      smartTitles[index] = rule;
    } else {
      smartTitles.add(rule);
    }
    await _db.upsert('smart_titles', rule.toMap());
    notifyListeners();
  }

  Future<void> deleteSmartTitle(String id) async {
    smartTitles.removeWhere((t) => t.id == id);
    await _db.deleteById('smart_titles', id);
    notifyListeners();
  }

  Future<void> saveTemplate(TxTemplate template) async {
    final index = templates.indexWhere((t) => t.id == template.id);
    if (index >= 0) {
      templates[index] = template;
    } else {
      templates.add(template);
    }
    await _db.upsert('templates', template.toMap());
    notifyListeners();
  }

  Future<void> deleteTemplate(String id) async {
    templates.removeWhere((t) => t.id == id);
    await _db.deleteById('templates', id);
    notifyListeners();
  }

  Future<Tx?> addFromTemplate(TxTemplate template) async {
    final now = DateTime.now();
    final income = template.type == TxType.income || template.type == TxType.debt;
    final tx = Tx(
      id: newId(),
      title: template.title,
      amount: income ? template.amount.abs() : -template.amount.abs(),
      categoryId: template.categoryId,
      accountId: template.accountId,
      note: template.note,
      date: now,
      createdAt: now,
      updatedAt: now,
      isPaid: true,
      type: income ? TxType.income : TxType.expense,
      recurrence: Recurrence.none,
      interval: 1,
      goalContribution: false,
    );
    await saveTransaction(tx, log: false);
    _log('create', 'transaction', tx.id, 'Added "${tx.title}" from template');
    notifyListeners();
    return tx;
  }

  Future<void> saveScannerTemplate(ScannerTemplate template) async {
    final index = scannerTemplates.indexWhere((t) => t.id == template.id);
    if (index >= 0) {
      scannerTemplates[index] = template;
    } else {
      scannerTemplates.add(template);
    }
    await _db.upsert('scanner_templates', template.toMap());
    notifyListeners();
  }

  Future<void> deleteScannerTemplate(String id) async {
    scannerTemplates.removeWhere((t) => t.id == id);
    await _db.deleteById('scanner_templates', id);
    notifyListeners();
  }

  void _log(String action, String entity, String entityId, String message) {
    final entry = ActivityLog(
      id: newId(),
      action: action,
      entity: entity,
      entityId: entityId,
      message: message,
      timestamp: DateTime.now(),
    );
    activity.insert(0, entry);
    if (activity.length > 300) {
      activity.removeRange(300, activity.length);
    }
    _db.upsert('activity_log', entry.toMap()).catchError((_) {});
  }

  Future<void> clearActivity() async {
    activity.clear();
    await _db.deleteWhere('activity_log', '1 = 1', const []);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Seeding & demo data
  // ---------------------------------------------------------------------------

  Future<void> seedDefaults() async {
    if (_allAccounts.isNotEmpty || categories.isNotEmpty) return;
    final now = DateTime.now();
    final defaults = _defaultCategories(now);
    categories = defaults;
    await _db.insertAll('categories', defaults.map((c) => c.toMap()).toList());

    final account = Account(
      id: 'acc_cash',
      name: 'Cash',
      icon: 'wallet',
      color: 0xFF2EC4A0,
      currency: settings.baseCurrency,
      initialBalance: 0,
      sortOrder: 0,
      archived: false,
      createdAt: now,
    );
    _allAccounts = [account];
    await _db.upsert('accounts', account.toMap());

    final rules = [
      SmartTitle(id: newId(), title: 'Starbucks', categoryId: 'cat_food', exactMatch: false, createdAt: now),
      SmartTitle(id: newId(), title: 'Uber', categoryId: 'cat_transport', exactMatch: false, createdAt: now),
      SmartTitle(id: newId(), title: 'Netflix', categoryId: 'cat_entertainment', exactMatch: false, createdAt: now),
      SmartTitle(id: newId(), title: 'Salary', categoryId: 'cat_salary', exactMatch: false, createdAt: now),
    ];
    smartTitles = rules;
    await _db.insertAll('smart_titles', rules.map((r) => r.toMap()).toList());
    _log('create', 'settings', 'seed', 'Created starter accounts and categories');
    notifyListeners();
  }

  List<Category> _defaultCategories(DateTime now) {
    final defs = <List<Object>>[
      // name, id, icon, color, isIncome, order
      ['Food & Dining', 'cat_food', 'restaurant', 0xFFF59E0B, false, 0],
      ['Groceries', 'cat_groceries', 'shopping_cart', 0xFF34D399, false, 1],
      ['Transport', 'cat_transport', 'directions_car', 0xFF60A5FA, false, 2],
      ['Shopping', 'cat_shopping', 'shopping_bag', 0xFFF472B6, false, 3],
      ['Bills & Utilities', 'cat_bills', 'bolt', 0xFFA78BFA, false, 4],
      ['Entertainment', 'cat_entertainment', 'movie', 0xFFF87171, false, 5],
      ['Health', 'cat_health', 'favorite', 0xFFFB7185, false, 6],
      ['Home', 'cat_home', 'home', 0xFF38BDF8, false, 7],
      ['Savings', 'cat_savings', 'savings', 0xFF2DD4BF, false, 8],
      ['Debt & Loans', 'cat_debt', 'payments', 0xFF94A3B8, false, 9],
      ['Travel', 'cat_travel', 'flight', 0xFF818CF8, false, 10],
      ['Transfer', 'cat_transfer', 'currency_exchange', 0xFF94A3B8, false, 11],
      ['Uncategorized', 'cat_uncategorized', 'category', 0xFF94A3B8, false, 12],
      ['Salary', 'cat_salary', 'work', 0xFF34D399, true, 13],
      ['Freelance', 'cat_freelance', 'brush', 0xFF60A5FA, true, 14],
      ['Investments', 'cat_investments', 'trending_up', 0xFFF59E0B, true, 15],
      ['Gifts', 'cat_gifts', 'redeem', 0xFFF472B6, true, 16],
      ['Other Income', 'cat_other_income', 'payments', 0xFF2DD4BF, true, 17],
    ];
    return defs.map((d) {
      return Category(
        id: d[1] as String,
        name: d[0] as String,
        icon: d[2] as String,
        color: d[3] as int,
        isIncome: d[4] as bool,
        sortOrder: d[5] as int,
        createdAt: now,
      );
    }).toList();
  }

  Future<void> _copyAssetToPhotos(String assetPath, String fileName) async {
    try {
      final bytes = (await rootBundle.load(assetPath)).buffer.asUint8List();
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory(p.join(dir.path, 'monee_photos'));
      if (!await folder.exists()) await folder.create(recursive: true);
      await File(p.join(folder.path, fileName)).writeAsBytes(bytes, flush: true);
    } catch (_) {}
  }

  Future<void> loadDemoData() async {
    await _clearAllData(keepSettings: true);
    final now = DateTime.now();
    final today = dateOnly(now);
    final rnd = Random(42);

    // Settings currency -> USD for the demo.
    settings = settings.copyWith(
      baseCurrency: 'USD',
      rates: settings.rates.isEmpty ? Map<String, double>.from(kFallbackRates) : settings.rates,
      onboardingDone: true,
      demoMode: true,
      homeTotalAccountIds: null,
      homeStripAccountIds: null,
    );
    await _persistSettings();
    Haptics.enabled = settings.haptics;

    categories = _defaultCategories(now);
    final extra = <List<Object>>[
      ['Coffee', 'cat_coffee', 'coffee', 0xFFC08457, false, 6],
      ['Subscriptions', 'cat_subscriptions', 'subscriptions', 0xFFA855F7, false, 6],
    ];
    for (final d in extra) {
      categories.add(Category(
        id: d[1] as String,
        name: d[0] as String,
        icon: d[2] as String,
        color: d[3] as int,
        isIncome: d[4] as bool,
        sortOrder: d[5] as int,
        createdAt: now,
      ));
    }
    await _db.insertAll('categories', categories.map((c) => c.toMap()).toList());

    _allAccounts = [
      Account(id: 'acc_cash', name: 'Cash', icon: 'wallet', color: 0xFF2EC4A0, currency: 'USD', initialBalance: 180, sortOrder: 0, archived: false, createdAt: now),
      Account(id: 'acc_bank', name: 'Everyday Bank', icon: 'bank', color: 0xFF60A5FA, currency: 'USD', initialBalance: 2450, sortOrder: 1, archived: false, createdAt: now),
      Account(id: 'acc_card', name: 'Travel Card', icon: 'card', color: 0xFFA855F7, currency: 'EUR', initialBalance: 320, sortOrder: 2, archived: false, createdAt: now),
    ];
    await _db.insertAll('accounts', _allAccounts.map((a) => a.toMap()).toList());

    final txList = <Tx>[];
    var counter = 0;
    Tx add({
      required String title,
      required double amount,
      required String categoryId,
      required String accountId,
      required DateTime date,
      String note = '',
      bool paid = true,
      TxType type = TxType.expense,
      Recurrence recurrence = Recurrence.none,
      int interval = 1,
      DateTime? endDate,
      String? photoPath,
      String? goalId,
      bool goalContribution = false,
    }) {
      counter++;
      final tx = Tx(
        id: 'demo_$counter',
        title: title,
        amount: amount,
        categoryId: categoryId,
        accountId: accountId,
        note: note,
        date: date,
        createdAt: date,
        updatedAt: date,
        isPaid: paid,
        type: type,
        recurrence: recurrence,
        interval: interval,
        endDate: endDate,
        photoPath: photoPath,
        goalId: goalId,
        goalContribution: goalContribution,
      );
      txList.add(tx);
      return tx;
    }

    // Recurring salary & rent for the last 3 months.
    for (var m = 0; m < 3; m++) {
      final salaryDate = DateTime(today.year, today.month - m, 1, 9, 0);
      add(
        title: 'Monthly salary',
        amount: 3200,
        categoryId: 'cat_salary',
        accountId: 'acc_bank',
        date: salaryDate,
        type: TxType.repetitive,
        recurrence: Recurrence.monthly,
        interval: 1,
        note: 'Acme Studio payroll',
      );
      final rentDate = DateTime(today.year, today.month - m, 3, 8, 0);
      add(
        title: 'Rent',
        amount: -950,
        categoryId: 'cat_home',
        accountId: 'acc_bank',
        date: rentDate,
        type: TxType.repetitive,
        recurrence: Recurrence.monthly,
        interval: 1,
      );
    }

    // Everyday spending across the last 80 days.
    final merchants = <List<Object>>[
      ['Blue Bottle Coffee', 'cat_coffee', 4.5, 7.5, 'acc_cash'],
      ['Whole Foods Market', 'cat_groceries', 28, 86, 'acc_bank'],
      ['Uber ride', 'cat_transport', 9, 24, 'acc_card'],
      ['Sweetgreen lunch', 'cat_food', 12, 19, 'acc_cash'],
      ['Amazon order', 'cat_shopping', 15, 72, 'acc_bank'],
      ['Cinema tickets', 'cat_entertainment', 14, 32, 'acc_card'],
      ['Pharmacy', 'cat_health', 8, 28, 'acc_bank'],
      ['Corner Bakery', 'cat_food', 6, 14, 'acc_cash'],
      ['Metro top-up', 'cat_transport', 10, 20, 'acc_card'],
      ['Bookshop', 'cat_shopping', 12, 34, 'acc_bank'],
    ];
    for (var day = 80; day >= 0; day--) {
      final date = today.subtract(Duration(days: day));
      final count = rnd.nextDouble() < 0.35 ? 2 : (rnd.nextDouble() < 0.75 ? 1 : 0);
      for (var i = 0; i < count; i++) {
        final m = merchants[rnd.nextInt(merchants.length)];
        final min = (m[2] as num).toDouble();
        final max = (m[3] as num).toDouble();
        final amount = -(min + rnd.nextDouble() * (max - min));
        add(
          title: m[0] as String,
          amount: double.parse(amount.toStringAsFixed(2)),
          categoryId: m[1] as String,
          accountId: m[4] as String,
          date: DateTime(date.year, date.month, date.day, 8 + rnd.nextInt(12), rnd.nextInt(60)),
        );
      }
    }

    // Utility bills.
    for (var m = 0; m < 2; m++) {
      add(
        title: 'Electricity bill',
        amount: -68.4 - m * 6.2,
        categoryId: 'cat_bills',
        accountId: 'acc_bank',
        date: DateTime(today.year, today.month - m, 12),
        type: TxType.repetitive,
        recurrence: Recurrence.monthly,
        interval: 1,
      );
      add(
        title: 'Internet',
        amount: -45,
        categoryId: 'cat_bills',
        accountId: 'acc_bank',
        date: DateTime(today.year, today.month - m, 15),
        type: TxType.repetitive,
        recurrence: Recurrence.monthly,
        interval: 1,
      );
    }

    // Subscriptions and upcoming bills.
    add(
      title: 'Netflix',
      amount: -15.99,
      categoryId: 'cat_subscriptions',
      accountId: 'acc_card',
      date: today.add(const Duration(days: 4)),
      paid: false,
      type: TxType.subscription,
      recurrence: Recurrence.monthly,
      interval: 1,
      note: 'Standard plan',
    );
    add(
      title: 'Spotify Duo',
      amount: -9.99,
      categoryId: 'cat_subscriptions',
      accountId: 'acc_card',
      date: today.subtract(const Duration(days: 2)),
      paid: false,
      type: TxType.subscription,
      recurrence: Recurrence.monthly,
      interval: 1,
    );
    add(
      title: 'Car insurance',
      amount: -78,
      categoryId: 'cat_bills',
      accountId: 'acc_bank',
      date: today.add(const Duration(days: 9)),
      paid: false,
      type: TxType.upcoming,
    );

    // One-off income and credit/debt examples.
    add(
      title: 'Freelance landing page',
      amount: 640,
      categoryId: 'cat_freelance',
      accountId: 'acc_bank',
      date: today.subtract(const Duration(days: 18)),
      type: TxType.income,
      note: 'Design sprint for Lumen Co.',
    );
    add(
      title: 'Dividend payout',
      amount: 42.6,
      categoryId: 'cat_investments',
      accountId: 'acc_bank',
      date: today.subtract(const Duration(days: 11)),
      type: TxType.income,
    );
    add(
      title: 'Loan to Alex',
      amount: -250,
      categoryId: 'cat_debt',
      accountId: 'acc_bank',
      date: today.subtract(const Duration(days: 34)),
      type: TxType.credit,
      note: 'Concert tickets, paid back next month',
    );
    add(
      title: 'Borrowed from Sam',
      amount: 150,
      categoryId: 'cat_debt',
      accountId: 'acc_cash',
      date: today.subtract(const Duration(days: 21)),
      type: TxType.debt,
      note: 'Dinner party deposit',
    );

    // Goals.
    goals = [
      Goal(id: 'goal_emergency', name: 'Emergency Fund', target: 5000, type: GoalType.savings, color: 0xFF2EC4A0, icon: 'shield', note: 'Six months of calm.', pinned: true, archived: false, createdAt: now, targetDate: today.add(const Duration(days: 240))),
      Goal(id: 'goal_japan', name: 'Japan Trip', target: 3200, type: GoalType.savings, color: 0xFFF472B6, icon: 'flight', note: 'Tokyo in spring.', pinned: true, archived: false, createdAt: now, targetDate: today.add(const Duration(days: 180))),
      Goal(id: 'goal_alex', name: 'Loan to Alex', target: 250, type: GoalType.lending, color: 0xFFF59E0B, icon: 'payments', note: 'To be repaid in May.', pinned: false, archived: false, createdAt: now),
    ];
    await _db.insertAll('goals', goals.map((g) => g.toMap()).toList());

    add(
      title: 'Emergency Fund · ${GoalType.savings.addLabel}',
      amount: -300,
      categoryId: kSavingsCategory,
      accountId: 'acc_bank',
      date: today.subtract(const Duration(days: 20)),
      goalId: 'goal_emergency',
      goalContribution: true,
      note: 'Monthly auto-save',
    );
    add(
      title: 'Emergency Fund · ${GoalType.savings.addLabel}',
      amount: -450,
      categoryId: kSavingsCategory,
      accountId: 'acc_bank',
      date: today.subtract(const Duration(days: 50)),
      goalId: 'goal_emergency',
      goalContribution: true,
    );
    add(
      title: 'Japan Trip · ${GoalType.savings.addLabel}',
      amount: -220,
      categoryId: kSavingsCategory,
      accountId: 'acc_bank',
      date: today.subtract(const Duration(days: 14)),
      goalId: 'goal_japan',
      goalContribution: true,
      note: 'Flights fund',
    );
    add(
      title: 'Japan Trip · ${GoalType.savings.addLabel}',
      amount: -400,
      categoryId: kSavingsCategory,
      accountId: 'acc_bank',
      date: today.subtract(const Duration(days: 44)),
      goalId: 'goal_japan',
      goalContribution: true,
    );
    add(
      title: 'Loan to Alex · ${GoalType.lending.addLabel}',
      amount: -250,
      categoryId: kDebtCategory,
      accountId: 'acc_bank',
      date: today.subtract(const Duration(days: 34)),
      goalId: 'goal_alex',
      goalContribution: true,
    );

    // Receipt photos (copied from bundled demo assets so the hero morph has something to show).
    await _copyAssetToPhotos('assets/images/demo_receipt.png', 'demo_receipt.png');
    await _copyAssetToPhotos('assets/images/demo_coffee.png', 'demo_coffee.png');
    final dir = await getApplicationDocumentsDirectory();
    final receiptPath = p.join(dir.path, 'monee_photos', 'demo_receipt.png');
    final coffeePath = p.join(dir.path, 'monee_photos', 'demo_coffee.png');
    final withPhoto = add(
      title: 'Whole Foods Market',
      amount: -64.27,
      categoryId: 'cat_groceries',
      accountId: 'acc_bank',
      date: today.subtract(const Duration(days: 3)),
      note: 'Weekly shop — receipt attached',
      photoPath: receiptPath,
    );
    add(
      title: 'Blue Bottle Coffee',
      amount: -6.75,
      categoryId: 'cat_coffee',
      accountId: 'acc_cash',
      date: today.subtract(const Duration(days: 1)),
      note: 'Flat white & croissant',
      photoPath: coffeePath,
    );
    // Keep reference so analyzer doesn't complain about unused local.
    assert(withPhoto.id.isNotEmpty);

    _allTransactions = txList;
    _sortTransactions();
    await _db.insertAll('transactions', _allTransactions.map((t) => t.toMap()).toList());

    budgets = [
      Budget(id: 'budget_essentials', name: 'Monthly Essentials', amount: 2200, period: BudgetPeriod.monthly, startDate: today, categoryIds: const ['cat_food', 'cat_groceries', 'cat_transport', 'cat_bills', 'cat_coffee'], accountId: null, color: 0xFF2EC4A0, icon: 'essentials', pinned: true, archived: false, rollover: false, createdAt: now),
      Budget(id: 'budget_fun', name: 'Guilt-free Fun', amount: 300, period: BudgetPeriod.monthly, startDate: today, categoryIds: const ['cat_shopping', 'cat_entertainment'], accountId: null, color: 0xFFF472B6, icon: 'sparkles', pinned: true, archived: false, rollover: false, createdAt: now),
      Budget(id: 'budget_travel', name: 'Travel Fund', amount: 400, period: BudgetPeriod.monthly, startDate: today, categoryIds: const ['cat_travel'], accountId: null, color: 0xFF60A5FA, icon: 'flight', pinned: false, archived: false, rollover: true, createdAt: now),
    ];
    await _db.insertAll('budgets', budgets.map((b) => b.toMap()).toList());

    smartTitles = [
      SmartTitle(id: 'st_1', title: 'Blue Bottle', categoryId: 'cat_coffee', exactMatch: false, createdAt: now),
      SmartTitle(id: 'st_2', title: 'Whole Foods', categoryId: 'cat_groceries', exactMatch: false, createdAt: now),
      SmartTitle(id: 'st_3', title: 'Uber', categoryId: 'cat_transport', exactMatch: false, createdAt: now),
      SmartTitle(id: 'st_4', title: 'Netflix', categoryId: 'cat_subscriptions', exactMatch: false, createdAt: now),
      SmartTitle(id: 'st_5', title: 'Spotify', categoryId: 'cat_subscriptions', exactMatch: false, createdAt: now),
      SmartTitle(id: 'st_6', title: 'salary', categoryId: 'cat_salary', exactMatch: false, createdAt: now),
      SmartTitle(id: 'st_7', title: 'Amazon', categoryId: 'cat_shopping', exactMatch: false, createdAt: now),
      SmartTitle(id: 'st_8', title: 'Salary', categoryId: 'cat_salary', exactMatch: false, createdAt: now),
    ];
    await _db.insertAll('smart_titles', smartTitles.map((t) => t.toMap()).toList());

    templates = [
      TxTemplate(id: 'tpl_coffee', name: 'Morning coffee', title: 'Blue Bottle Coffee', amount: 6.75, categoryId: 'cat_coffee', accountId: 'acc_cash', type: TxType.expense, note: 'Flat white', icon: 'coffee', createdAt: now),
      TxTemplate(id: 'tpl_groceries', name: 'Weekly groceries', title: 'Whole Foods Market', amount: 60, categoryId: 'cat_groceries', accountId: 'acc_bank', type: TxType.expense, note: '', icon: 'shopping_cart', createdAt: now),
      TxTemplate(id: 'tpl_salary', name: 'Salary', title: 'Monthly salary', amount: 3200, categoryId: 'cat_salary', accountId: 'acc_bank', type: TxType.income, note: '', icon: 'work', createdAt: now),
    ];
    await _db.insertAll('templates', templates.map((t) => t.toMap()).toList());

    scannerTemplates = [
      ScannerTemplate(id: 'scan_1', name: 'Card purchase alert', contains: 'purchase', titleBefore: 'at ', titleAfter: ' for', amountBefore: 'for ', amountAfter: '.', categoryId: 'cat_shopping', createdAt: now),
      ScannerTemplate(id: 'scan_2', name: 'UPI debit', contains: 'debited', titleBefore: 'to ', titleAfter: ' ', amountBefore: 'Rs.', amountAfter: ' ', categoryId: 'cat_food', createdAt: now),
    ];
    await _db.insertAll('scanner_templates', scannerTemplates.map((t) => t.toMap()).toList());

    activity = [
      ActivityLog(id: 'act_1', action: 'create', entity: 'settings', entityId: 'demo', message: 'Loaded demo data', timestamp: now),
    ];
    await _db.insertAll('activity_log', activity.map((a) => a.toMap()).toList());
    notifyListeners();
  }

  Future<void> _clearAllData({required bool keepSettings}) async {
    await _db.clearAll();
    _allAccounts = [];
    categories = [];
    _allTransactions = [];
    budgets = [];
    goals = [];
    smartTitles = [];
    templates = [];
    scannerTemplates = [];
    activity = [];
    _upiAttempts.clear();
    _undoTx = null;
    _secretsRevealed = false;
    if (!keepSettings) {
      final pin = settings.pinHash;
      final pinOn = settings.pinEnabled;
      settings = AppSettings(
        baseCurrency: settings.baseCurrency,
        rates: Map<String, double>.from(kFallbackRates),
        accent: settings.accent,
        pinHash: pin,
        pinEnabled: pinOn,
      );
      SecurityService.instance.setSecureScreen(false);
      await _persistSettings();
    } else if (settings.hiddenAccountIds.isNotEmpty) {
      settings = settings.copyWith(hiddenAccountIds: const []);
      await _persistSettings();
    }
  }

  Future<void> resetAll() async {
    await _clearAllData(keepSettings: false);
    notifyListeners();
  }

  /// Creates the starter categories, smart rules and the first account from
  /// the onboarding setup form, then marks onboarding complete.
  Future<void> completeOnboarding({
    required String name,
    required String baseCurrency,
    required String accountName,
    required String accountIcon,
    required int accountColor,
    required double initialBalance,
  }) async {
    final now = DateTime.now();
    final currencyCode = kCurrencies.any((c) => c.code == baseCurrency) ? baseCurrency : 'USD';
    if (categories.isEmpty) {
      final defaults = _defaultCategories(now);
      categories = defaults;
      await _db.insertAll('categories', defaults.map((c) => c.toMap()).toList());
    }
    if (smartTitles.isEmpty) {
      final rules = [
        SmartTitle(id: newId(), title: 'Starbucks', categoryId: 'cat_food', exactMatch: false, createdAt: now),
        SmartTitle(id: newId(), title: 'Uber', categoryId: 'cat_transport', exactMatch: false, createdAt: now),
        SmartTitle(id: newId(), title: 'Netflix', categoryId: 'cat_entertainment', exactMatch: false, createdAt: now),
        SmartTitle(id: newId(), title: 'Salary', categoryId: 'cat_salary', exactMatch: false, createdAt: now),
      ];
      smartTitles = rules;
      await _db.insertAll('smart_titles', rules.map((r) => r.toMap()).toList());
    }
    final cleanAccountName = accountName.trim().isEmpty ? 'Cash' : accountName.trim();
    final cleanUserName = name.trim();
    final safeBalance = initialBalance.isFinite ? initialBalance : 0.0;
    if (_allAccounts.isEmpty) {
      await saveAccount(Account(
        id: newId(),
        name: cleanAccountName,
        icon: accountIcon,
        color: accountColor,
        currency: currencyCode,
        initialBalance: safeBalance,
        sortOrder: 0,
        archived: false,
        createdAt: now,
      ));
    } else if (_allAccounts.length == 1 && _allTransactions.isEmpty) {
      final only = _allAccounts.first;
      await saveAccount(only.copyWith(
        name: cleanAccountName,
        icon: accountIcon,
        color: accountColor,
        currency: currencyCode,
        initialBalance: safeBalance,
      ));
    }
    _log('create', 'settings', 'onboarding', 'Completed onboarding');
    await updateSettings(settings.copyWith(
      name: cleanUserName,
      baseCurrency: currencyCode,
      onboardingDone: true,
      demoMode: false,
    ));
  }

  /// Removes everything loaded for the demo and reopens onboarding so the
  /// person can start with their own ledger or explore the demo again.
  Future<void> exitDemoMode() async {
    await _clearAllData(keepSettings: true);
    await updateSettings(settings.copyWith(demoMode: false, onboardingDone: false, hiddenAccountIds: const []));
  }

  // ---------------------------------------------------------------------------
  // Backup, restore, CSV
  // ---------------------------------------------------------------------------

  BackupBundle buildBackup() => BackupBundle(
        version: 1,
        exportedAt: DateTime.now().toIso8601String(),
        accounts: _allAccounts,
        categories: categories,
        transactions: _allTransactions,
        budgets: budgets,
        goals: goals,
        smartTitles: smartTitles,
        templates: templates,
        scannerTemplates: scannerTemplates,
        activity: activity,
        settings: settings,
      );

  Future<String> exportBackupToFile() async {
    final dir = await getApplicationDocumentsDirectory();
    final stamp = DateFormat('yyyyMMdd-HHmm').format(DateTime.now());
    final file = File(p.join(dir.path, 'monee-backup-$stamp.json'));
    await file.writeAsString(jsonEncode(buildBackup().toJson()), flush: true);
    return file.path;
  }

  Future<bool> restoreBackupJson(String raw, {bool replace = true}) async {
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      List<Map<String, dynamic>> listOf(String key) {
        final value = data[key];
        if (value is List) {
          return value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
        return const [];
      }

      final newAccounts = listOf('accounts').map(Account.fromMap).toList();
      final newCategories = listOf('categories').map(Category.fromMap).toList();
      final newTx = listOf('transactions').map(Tx.fromMap).toList();
      final newBudgets = listOf('budgets').map(Budget.fromMap).toList();
      final newGoals = listOf('goals').map(Goal.fromMap).toList();
      final newTitles = listOf('smartTitles').map(SmartTitle.fromMap).toList();
      final newTemplates = listOf('templates').map(TxTemplate.fromMap).toList();
      final newScanners = listOf('scannerTemplates').map(ScannerTemplate.fromMap).toList();
      final newActivity = listOf('activity').map(ActivityLog.fromMap).toList();
      if (newAccounts.isEmpty && newCategories.isEmpty) return false;

      AppSettings importedSettings = settings;
      final rawSettings = data['settings'];
      if (rawSettings is Map) {
        final parsed = AppSettings.fromJson(Map<String, dynamic>.from(rawSettings));
        importedSettings = settings.copyWith(
          themeMode: parsed.themeMode,
          accent: parsed.accent,
          name: parsed.name,
          baseCurrency: parsed.baseCurrency,
          dateFormat: parsed.dateFormat,
          rates: parsed.rates.isEmpty ? settings.rates : parsed.rates,
          hideAmounts: parsed.hideAmounts,
          homeSections: parsed.homeSections,
          homeSectionOrder: parsed.homeSectionOrder,
          homeTotalAccountIds: parsed.homeTotalAccountIds,
          homeStripAccountIds: parsed.homeStripAccountIds,
          onboardingDone: true,
          demoMode: false,
        );
      } else {
        importedSettings = settings.copyWith(onboardingDone: true, demoMode: false);
      }

      if (replace) {
        await _db.clearAll();
      }
      final existingAccountIds = replace ? <String>{} : _allAccounts.map((a) => a.id).toSet();
      final existingCategoryIds = replace ? <String>{} : categories.map((c) => c.id).toSet();
      final existingTxIds = replace ? <String>{} : _allTransactions.map((t) => t.id).toSet();

      final accountsToAdd = newAccounts.where((a) => !existingAccountIds.contains(a.id)).toList();
      final categoriesToAdd = newCategories.where((c) => !existingCategoryIds.contains(c.id)).toList();
      final txToAdd = newTx.where((t) => !existingTxIds.contains(t.id)).toList();

      if (replace) {
        _allAccounts = newAccounts;
        categories = newCategories;
        _allTransactions = newTx;
        budgets = newBudgets;
        goals = newGoals;
        smartTitles = newTitles;
        templates = newTemplates;
        scannerTemplates = newScanners;
        activity = newActivity;
      } else {
        _allAccounts.addAll(accountsToAdd);
        categories.addAll(categoriesToAdd);
        _allTransactions.addAll(txToAdd);
        for (final b in newBudgets) {
          if (!budgets.any((e) => e.id == b.id)) budgets.add(b);
        }
        for (final g in newGoals) {
          if (!goals.any((e) => e.id == g.id)) goals.add(g);
        }
        for (final s in newTitles) {
          if (!smartTitles.any((e) => e.id == s.id)) smartTitles.add(s);
        }
        for (final t in newTemplates) {
          if (!templates.any((e) => e.id == t.id)) templates.add(t);
        }
        for (final s in newScanners) {
          if (!scannerTemplates.any((e) => e.id == s.id)) scannerTemplates.add(s);
        }
      }
      _sortTransactions();
      await _db.insertAll('accounts', accountsToAdd.map((a) => a.toMap()).toList());
      await _db.insertAll('categories', categoriesToAdd.map((c) => c.toMap()).toList());
      await _db.insertAll('transactions', txToAdd.map((t) => t.toMap()).toList());
      if (replace) {
        await _db.insertAll('budgets', budgets.map((b) => b.toMap()).toList());
        await _db.insertAll('goals', goals.map((g) => g.toMap()).toList());
        await _db.insertAll('smart_titles', smartTitles.map((s) => s.toMap()).toList());
        await _db.insertAll('templates', templates.map((t) => t.toMap()).toList());
        await _db.insertAll('scanner_templates', scannerTemplates.map((s) => s.toMap()).toList());
        await _db.insertAll('activity_log', activity.map((a) => a.toMap()).toList());
      } else {
        await _db.insertAll('budgets', newBudgets.where((b) => budgets.contains(b)).map((b) => b.toMap()).toList());
        await _db.insertAll('goals', newGoals.where((g) => goals.contains(g)).map((g) => g.toMap()).toList());
        await _db.insertAll('smart_titles', newTitles.map((s) => s.toMap()).toList());
        await _db.insertAll('templates', newTemplates.map((t) => t.toMap()).toList());
        await _db.insertAll('scanner_templates', newScanners.map((s) => s.toMap()).toList());
      }
      final validHiddenIds = _allAccounts.map((a) => a.id).toSet();
      List<String>? validHomeIds(List<String>? ids) =>
          ids == null ? null : ids.where(validHiddenIds.contains).toList();
      importedSettings = importedSettings.copyWith(
        hiddenAccountIds: importedSettings.hiddenAccountIds.where(validHiddenIds.contains).toList(),
        homeTotalAccountIds: validHomeIds(importedSettings.homeTotalAccountIds),
        homeStripAccountIds: validHomeIds(importedSettings.homeStripAccountIds),
      );
      _secretsRevealed = false;
      await updateSettings(importedSettings);
      if (_allAccounts.isEmpty) await seedDefaults();
      _log('create', 'backup', 'restore', 'Restored a backup with ${txToAdd.length} transactions');
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  String exportCsv() {
    final buffer = StringBuffer('date,title,amount,currency,account,category,type,paid,note\n');
    String esc(String value) => '"${value.replaceAll('"', '""')}"';
    for (final tx in transactions) {
      final account = _findAccount(tx.accountId);
      final currency = account?.currency ?? settings.baseCurrency;
      buffer.writeln([
        esc(tx.date.toIso8601String()),
        esc(tx.title),
        esc(tx.amount.toStringAsFixed(2)),
        esc(currency),
        esc(account?.name ?? ''),
        esc(categoryName(tx.categoryId)),
        esc(tx.type.name),
        esc(tx.isPaid ? 'true' : 'false'),
        esc(tx.note),
      ].join(','));
    }
    return buffer.toString();
  }

  List<String> _parseCsvLine(String line) {
    final cells = <String>[];
    final current = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < line.length && line[i + 1] == '"') {
            current.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          current.write(ch);
        }
      } else if (ch == '"') {
        inQuotes = true;
      } else if (ch == ',') {
        cells.add(current.toString());
        current.clear();
      } else {
        current.write(ch);
      }
    }
    cells.add(current.toString());
    return cells;
  }

  Future<int> importCsv(String content) async {
    final lines = content.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty).toList();
    if (lines.isEmpty) return 0;
    var imported = 0;
    var start = 0;
    final header = _parseCsvLine(lines.first).map((e) => e.toLowerCase().trim()).toList();
    if (header.contains('date') || header.contains('title')) start = 1;
    if (_allAccounts.isEmpty) await seedDefaults();
    for (var i = start; i < lines.length; i++) {
      final cells = _parseCsvLine(lines[i]);
      if (cells.length < 3) continue;
      final date = DateTime.tryParse(cells[0].trim()) ?? DateTime.now();
      final title = cells[1].trim();
      final amount = double.tryParse(cells[2].trim().replaceAll(',', ''));
      if (title.isEmpty || amount == null || amount == 0) continue;
      final currency = cells.length > 3 && cells[3].trim().isNotEmpty ? cells[3].trim().toUpperCase() : settings.baseCurrency;
      final accountName = cells.length > 4 ? cells[4].trim() : '';
      final categoryText = cells.length > 5 ? cells[5].trim() : '';
      final note = cells.length > 8 ? cells[8].trim() : '';

      Account? account;
      for (final a in _allAccounts) {
        if (a.name.toLowerCase() == accountName.toLowerCase()) account = a;
      }
      account ??= _allAccounts.first;
      if (currency != account.currency) {
        final existing = _allAccounts.where((a) => a.currency == currency).toList();
        if (existing.isNotEmpty) {
          account = existing.first;
        }
      }

      Category? category;
      if (categoryText.isNotEmpty) {
        for (final c in categories) {
          if (c.name.toLowerCase() == categoryText.toLowerCase() ||
              categoryName(c.id).toLowerCase() == categoryText.toLowerCase()) {
            category = c;
          }
        }
        if (category == null) {
          final isIncome = amount > 0;
          category = Category(
            id: 'cat_${newId()}',
            name: categoryText,
            color: 0xFF94A3B8,
            icon: 'category',
            isIncome: isIncome,
            parentId: null,
            sortOrder: categories.length,
            createdAt: DateTime.now(),
          );
          categories.add(category);
          await _db.upsert('categories', category.toMap());
        }
      }
      category ??= categoryById(amount > 0 ? kFallbackIncomeCategory : kFallbackExpenseCategory);
      final now = DateTime.now();
      final tx = Tx(
        id: newId(),
        title: title,
        amount: amount,
        categoryId: category?.id ?? (amount > 0 ? kFallbackIncomeCategory : kFallbackExpenseCategory),
        accountId: account.id,
        note: note,
        date: date,
        createdAt: now,
        updatedAt: now,
        isPaid: true,
        type: amount > 0 ? TxType.income : TxType.expense,
        recurrence: Recurrence.none,
        interval: 1,
        goalContribution: false,
      );
      _allTransactions.add(tx);
      await _db.upsert('transactions', tx.toMap());
      imported++;
    }
    _sortTransactions();
    if (imported > 0) {
      _log('create', 'backup', 'csv', 'Imported $imported transactions from CSV');
    }
    notifyListeners();
    return imported;
  }
}
