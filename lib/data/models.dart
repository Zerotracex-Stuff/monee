import 'dart:convert';

const Object kUnset = Object();

enum TxType { expense, income, upcoming, subscription, repetitive, credit, debt, transfer }

extension TxTypeX on TxType {
  String get label => switch (this) {
        TxType.expense => 'Expense',
        TxType.income => 'Income',
        TxType.upcoming => 'Upcoming',
        TxType.subscription => 'Subscription',
        TxType.repetitive => 'Recurring',
        TxType.credit => 'Lent',
        TxType.debt => 'Borrowed',
        TxType.transfer => 'Transfer',
      };

  bool get isSpecial =>
      this == TxType.upcoming ||
      this == TxType.subscription ||
      this == TxType.repetitive ||
      this == TxType.credit ||
      this == TxType.debt;
}

enum Recurrence { none, daily, weekly, monthly, yearly }

extension RecurrenceX on Recurrence {
  String get label => switch (this) {
        Recurrence.none => 'One time',
        Recurrence.daily => 'Daily',
        Recurrence.weekly => 'Weekly',
        Recurrence.monthly => 'Monthly',
        Recurrence.yearly => 'Yearly',
      };
}

enum BudgetPeriod { weekly, monthly, yearly, daily, custom }

extension BudgetPeriodX on BudgetPeriod {
  String get label => switch (this) {
        BudgetPeriod.weekly => 'Weekly',
        BudgetPeriod.monthly => 'Monthly',
        BudgetPeriod.yearly => 'Yearly',
        BudgetPeriod.daily => 'Daily',
        BudgetPeriod.custom => 'Custom',
      };
}

enum GoalType { savings, lending, borrowing }

extension GoalTypeX on GoalType {
  String get label => switch (this) {
        GoalType.savings => 'Savings goal',
        GoalType.lending => 'Loan given',
        GoalType.borrowing => 'Loan taken',
      };
  String get addLabel => switch (this) {
        GoalType.savings => 'Add money',
        GoalType.lending => 'Lend more',
        GoalType.borrowing => 'Repay',
      };
  String get withdrawLabel => switch (this) {
        GoalType.savings => 'Withdraw',
        GoalType.lending => 'Received back',
        GoalType.borrowing => 'Borrow more',
      };
}

DateTime parseDate(dynamic value) {
  if (value is DateTime) return value;
  if (value == null) return DateTime.now();
  return DateTime.tryParse(value.toString()) ?? DateTime.now();
}

DateTime? parseDateOrNull(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  final s = value.toString();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s);
}

List<String> _decodeList(dynamic value) {
  if (value == null) return const [];
  if (value is List) return value.map((e) => e.toString()).toList();
  try {
    final decoded = jsonDecode(value.toString());
    if (decoded is List) return decoded.map((e) => e.toString()).toList();
  } catch (_) {}
  return const [];
}

String _encodeList(List<String> list) => jsonEncode(list);

Map<String, String> _decodeStringMap(dynamic value) {
  final out = <String, String>{};
  dynamic decoded = value;
  if (value is String) {
    if (value.isEmpty) return out;
    try {
      decoded = jsonDecode(value);
    } catch (_) {
      return out;
    }
  }
  if (decoded is Map) {
    decoded.forEach((key, val) {
      final k = key.toString().trim();
      if (k.isNotEmpty && val != null) out[k] = val.toString();
    });
  }
  return out;
}

Map<String, double> _decodeDoubleMap(dynamic value) {
  final out = <String, double>{};
  if (value == null) return out;
  dynamic decoded = value;
  if (value is String) {
    if (value.isEmpty) return out;
    try {
      decoded = jsonDecode(value);
    } catch (_) {
      return out;
    }
  }
  if (decoded is Map) {
    decoded.forEach((key, v) {
      if (v is num) out[key.toString()] = v.toDouble();
    });
  }
  return out;
}

String _encodeDoubleMap(Map<String, double> map) => jsonEncode(map);

class Account {
  final String id;
  final String name;
  final String icon;
  final int color;
  final String currency;
  final double initialBalance;
  final int sortOrder;
  final bool archived;
  final DateTime createdAt;

  const Account({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.currency,
    required this.initialBalance,
    required this.sortOrder,
    required this.archived,
    required this.createdAt,
  });

  Account copyWith({
    String? name,
    String? icon,
    int? color,
    String? currency,
    double? initialBalance,
    int? sortOrder,
    bool? archived,
  }) =>
      Account(
        id: id,
        name: name ?? this.name,
        icon: icon ?? this.icon,
        color: color ?? this.color,
        currency: currency ?? this.currency,
        initialBalance: initialBalance ?? this.initialBalance,
        sortOrder: sortOrder ?? this.sortOrder,
        archived: archived ?? this.archived,
        createdAt: createdAt,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'icon': icon,
        'color': color,
        'currency': currency,
        'initialBalance': initialBalance,
        'sortOrder': sortOrder,
        'archived': archived ? 1 : 0,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Account.fromMap(Map<String, dynamic> m) => Account(
        id: m['id'] as String,
        name: (m['name'] ?? 'Account') as String,
        icon: (m['icon'] ?? 'wallet') as String,
        color: (m['color'] as num?)?.toInt() ?? 0xFF2EC4A0,
        currency: (m['currency'] ?? 'USD') as String,
        initialBalance: (m['initialBalance'] as num?)?.toDouble() ?? 0,
        sortOrder: (m['sortOrder'] as num?)?.toInt() ?? 0,
        archived: (m['archived'] as num?)?.toInt() == 1,
        createdAt: parseDate(m['createdAt']),
      );
}

class Category {
  final String id;
  final String name;
  final int color;
  final String icon;
  final bool isIncome;
  final String? parentId;
  final int sortOrder;
  final DateTime createdAt;

  const Category({
    required this.id,
    required this.name,
    required this.color,
    required this.icon,
    required this.isIncome,
    this.parentId,
    required this.sortOrder,
    required this.createdAt,
  });

  Category copyWith({
    String? name,
    int? color,
    String? icon,
    bool? isIncome,
    Object? parentId = kUnset,
    int? sortOrder,
  }) =>
      Category(
        id: id,
        name: name ?? this.name,
        color: color ?? this.color,
        icon: icon ?? this.icon,
        isIncome: isIncome ?? this.isIncome,
        parentId: parentId == kUnset ? this.parentId : parentId as String?,
        sortOrder: sortOrder ?? this.sortOrder,
        createdAt: createdAt,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'color': color,
        'icon': icon,
        'isIncome': isIncome ? 1 : 0,
        'parentId': parentId,
        'sortOrder': sortOrder,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Category.fromMap(Map<String, dynamic> m) => Category(
        id: m['id'] as String,
        name: (m['name'] ?? 'Category') as String,
        color: (m['color'] as num?)?.toInt() ?? 0xFF2EC4A0,
        icon: (m['icon'] ?? 'category') as String,
        isIncome: (m['isIncome'] as num?)?.toInt() == 1,
        parentId: m['parentId'] as String?,
        sortOrder: (m['sortOrder'] as num?)?.toInt() ?? 0,
        createdAt: parseDate(m['createdAt']),
      );
}

class Tx {
  final String id;
  final String title;
  /// Signed amount: negative is money out, positive is money in.
  final double amount;
  final String categoryId;
  final String accountId;
  final String note;
  final DateTime date;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isPaid;
  final TxType type;
  final Recurrence recurrence;
  final int interval;
  final DateTime? endDate;
  final String? photoPath;
  final String? goalId;
  final bool goalContribution;
  final String? linkedId;
  /// When true the transaction is left out of every budget's spending.
  final bool excludeFromBudget;

  const Tx({
    required this.id,
    required this.title,
    required this.amount,
    required this.categoryId,
    required this.accountId,
    required this.note,
    required this.date,
    required this.createdAt,
    required this.updatedAt,
    required this.isPaid,
    required this.type,
    required this.recurrence,
    required this.interval,
    this.endDate,
    this.photoPath,
    this.goalId,
    required this.goalContribution,
    this.linkedId,
    this.excludeFromBudget = false,
  });

  bool get isIncome => amount >= 0;

  Tx copyWith({
    String? id,
    String? title,
    double? amount,
    String? categoryId,
    String? accountId,
    String? note,
    DateTime? date,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isPaid,
    TxType? type,
    Recurrence? recurrence,
    int? interval,
    Object? endDate = kUnset,
    Object? photoPath = kUnset,
    Object? goalId = kUnset,
    bool? goalContribution,
    Object? linkedId = kUnset,
    bool? excludeFromBudget,
  }) =>
      Tx(
        id: id ?? this.id,
        title: title ?? this.title,
        amount: amount ?? this.amount,
        categoryId: categoryId ?? this.categoryId,
        accountId: accountId ?? this.accountId,
        note: note ?? this.note,
        date: date ?? this.date,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        isPaid: isPaid ?? this.isPaid,
        type: type ?? this.type,
        recurrence: recurrence ?? this.recurrence,
        interval: interval ?? this.interval,
        endDate: endDate == kUnset ? this.endDate : endDate as DateTime?,
        photoPath: photoPath == kUnset ? this.photoPath : photoPath as String?,
        goalId: goalId == kUnset ? this.goalId : goalId as String?,
        goalContribution: goalContribution ?? this.goalContribution,
        linkedId: linkedId == kUnset ? this.linkedId : linkedId as String?,
        excludeFromBudget: excludeFromBudget ?? this.excludeFromBudget,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'amount': amount,
        'categoryId': categoryId,
        'accountId': accountId,
        'note': note,
        'date': date.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'isPaid': isPaid ? 1 : 0,
        'type': type.index,
        'recurrence': recurrence.index,
        'interval': interval,
        'endDate': endDate?.toIso8601String(),
        'photoPath': photoPath,
        'goalId': goalId,
        'goalContribution': goalContribution ? 1 : 0,
        'linkedId': linkedId,
        'excludeFromBudget': excludeFromBudget ? 1 : 0,
      };

  factory Tx.fromMap(Map<String, dynamic> m) => Tx(
        id: m['id'] as String,
        title: (m['title'] ?? '') as String,
        amount: (m['amount'] as num?)?.toDouble() ?? 0,
        categoryId: (m['categoryId'] ?? '') as String,
        accountId: (m['accountId'] ?? '') as String,
        note: (m['note'] ?? '') as String,
        date: parseDate(m['date']),
        createdAt: parseDate(m['createdAt']),
        updatedAt: parseDate(m['updatedAt']),
        isPaid: (m['isPaid'] as num?)?.toInt() == 1,
        type: TxType.values[((m['type'] as num?)?.toInt() ?? 0).clamp(0, TxType.values.length - 1)],
        recurrence:
            Recurrence.values[((m['recurrence'] as num?)?.toInt() ?? 0).clamp(0, Recurrence.values.length - 1)],
        interval: (m['interval'] as num?)?.toInt() ?? 1,
        endDate: parseDateOrNull(m['endDate']),
        photoPath: m['photoPath'] as String?,
        goalId: m['goalId'] as String?,
        goalContribution: (m['goalContribution'] as num?)?.toInt() == 1,
        linkedId: m['linkedId'] as String?,
        excludeFromBudget: (m['excludeFromBudget'] as num?)?.toInt() == 1,
      );
}

class Budget {
  final String id;
  final String name;
  final double amount;
  final BudgetPeriod period;
  final DateTime startDate;
  final DateTime? endDate;
  final List<String> categoryIds;
  final Map<String, double> categoryLimits;
  final String? accountId;
  final int color;
  final String icon;
  final bool pinned;
  final bool archived;
  final bool rollover;
  final DateTime createdAt;

  const Budget({
    required this.id,
    required this.name,
    required this.amount,
    required this.period,
    required this.startDate,
    this.endDate,
    required this.categoryIds,
    this.categoryLimits = const {},
    this.accountId,
    required this.color,
    required this.icon,
    required this.pinned,
    required this.archived,
    required this.rollover,
    required this.createdAt,
  });

  Budget copyWith({
    String? name,
    double? amount,
    BudgetPeriod? period,
    DateTime? startDate,
    Object? endDate = kUnset,
    List<String>? categoryIds,
    Map<String, double>? categoryLimits,
    Object? accountId = kUnset,
    int? color,
    String? icon,
    bool? pinned,
    bool? archived,
    bool? rollover,
  }) =>
      Budget(
        id: id,
        name: name ?? this.name,
        amount: amount ?? this.amount,
        period: period ?? this.period,
        startDate: startDate ?? this.startDate,
        endDate: endDate == kUnset ? this.endDate : endDate as DateTime?,
        categoryIds: categoryIds ?? this.categoryIds,
        categoryLimits: categoryLimits ?? this.categoryLimits,
        accountId: accountId == kUnset ? this.accountId : accountId as String?,
        color: color ?? this.color,
        icon: icon ?? this.icon,
        pinned: pinned ?? this.pinned,
        archived: archived ?? this.archived,
        rollover: rollover ?? this.rollover,
        createdAt: createdAt,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'amount': amount,
        'period': period.index,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
        'categoryIds': _encodeList(categoryIds),
        'categoryLimits': _encodeDoubleMap(categoryLimits),
        'accountId': accountId,
        'color': color,
        'icon': icon,
        'pinned': pinned ? 1 : 0,
        'archived': archived ? 1 : 0,
        'rollover': rollover ? 1 : 0,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Budget.fromMap(Map<String, dynamic> m) => Budget(
        id: m['id'] as String,
        name: (m['name'] ?? '') as String,
        amount: (m['amount'] as num?)?.toDouble() ?? 0,
        period: BudgetPeriod.values[((m['period'] as num?)?.toInt() ?? 1).clamp(0, BudgetPeriod.values.length - 1)],
        startDate: parseDate(m['startDate']),
        endDate: parseDateOrNull(m['endDate']),
        categoryIds: _decodeList(m['categoryIds']),
        categoryLimits: _decodeDoubleMap(m['categoryLimits']),
        accountId: m['accountId'] as String?,
        color: (m['color'] as num?)?.toInt() ?? 0xFF2EC4A0,
        icon: (m['icon'] ?? 'budget') as String,
        pinned: (m['pinned'] as num?)?.toInt() == 1,
        archived: (m['archived'] as num?)?.toInt() == 1,
        rollover: (m['rollover'] as num?)?.toInt() == 1,
        createdAt: parseDate(m['createdAt']),
      );
}

class Goal {
  final String id;
  final String name;
  final double target;
  final GoalType type;
  final DateTime? targetDate;
  final int color;
  final String icon;
  final String note;
  final bool pinned;
  final bool archived;
  final DateTime createdAt;

  const Goal({
    required this.id,
    required this.name,
    required this.target,
    required this.type,
    this.targetDate,
    required this.color,
    required this.icon,
    required this.note,
    required this.pinned,
    required this.archived,
    required this.createdAt,
  });

  Goal copyWith({
    String? name,
    double? target,
    GoalType? type,
    Object? targetDate = kUnset,
    int? color,
    String? icon,
    String? note,
    bool? pinned,
    bool? archived,
  }) =>
      Goal(
        id: id,
        name: name ?? this.name,
        target: target ?? this.target,
        type: type ?? this.type,
        targetDate: targetDate == kUnset ? this.targetDate : targetDate as DateTime?,
        color: color ?? this.color,
        icon: icon ?? this.icon,
        note: note ?? this.note,
        pinned: pinned ?? this.pinned,
        archived: archived ?? this.archived,
        createdAt: createdAt,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'target': target,
        'type': type.index,
        'targetDate': targetDate?.toIso8601String(),
        'color': color,
        'icon': icon,
        'note': note,
        'pinned': pinned ? 1 : 0,
        'archived': archived ? 1 : 0,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Goal.fromMap(Map<String, dynamic> m) => Goal(
        id: m['id'] as String,
        name: (m['name'] ?? '') as String,
        target: (m['target'] as num?)?.toDouble() ?? 0,
        type: GoalType.values[((m['type'] as num?)?.toInt() ?? 0).clamp(0, GoalType.values.length - 1)],
        targetDate: parseDateOrNull(m['targetDate']),
        color: (m['color'] as num?)?.toInt() ?? 0xFF7C5CFF,
        icon: (m['icon'] ?? 'flag') as String,
        note: (m['note'] ?? '') as String,
        pinned: (m['pinned'] as num?)?.toInt() == 1,
        archived: (m['archived'] as num?)?.toInt() == 1,
        createdAt: parseDate(m['createdAt']),
      );
}

class SmartTitle {
  final String id;
  final String title;
  final String categoryId;
  final bool exactMatch;
  final DateTime createdAt;

  const SmartTitle({
    required this.id,
    required this.title,
    required this.categoryId,
    required this.exactMatch,
    required this.createdAt,
  });

  SmartTitle copyWith({String? title, String? categoryId, bool? exactMatch}) => SmartTitle(
        id: id,
        title: title ?? this.title,
        categoryId: categoryId ?? this.categoryId,
        exactMatch: exactMatch ?? this.exactMatch,
        createdAt: createdAt,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'categoryId': categoryId,
        'exactMatch': exactMatch ? 1 : 0,
        'createdAt': createdAt.toIso8601String(),
      };

  factory SmartTitle.fromMap(Map<String, dynamic> m) => SmartTitle(
        id: m['id'] as String,
        title: (m['title'] ?? '') as String,
        categoryId: (m['categoryId'] ?? '') as String,
        exactMatch: (m['exactMatch'] as num?)?.toInt() == 1,
        createdAt: parseDate(m['createdAt']),
      );
}

class TxTemplate {
  final String id;
  final String name;
  final String title;
  final double amount;
  final String categoryId;
  final String accountId;
  final TxType type;
  final String note;
  final String icon;
  final DateTime createdAt;

  const TxTemplate({
    required this.id,
    required this.name,
    required this.title,
    required this.amount,
    required this.categoryId,
    required this.accountId,
    required this.type,
    required this.note,
    required this.icon,
    required this.createdAt,
  });

  TxTemplate copyWith({
    String? name,
    String? title,
    double? amount,
    String? categoryId,
    String? accountId,
    TxType? type,
    String? note,
    String? icon,
  }) =>
      TxTemplate(
        id: id,
        name: name ?? this.name,
        title: title ?? this.title,
        amount: amount ?? this.amount,
        categoryId: categoryId ?? this.categoryId,
        accountId: accountId ?? this.accountId,
        type: type ?? this.type,
        note: note ?? this.note,
        icon: icon ?? this.icon,
        createdAt: createdAt,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'title': title,
        'amount': amount,
        'categoryId': categoryId,
        'accountId': accountId,
        'type': type.index,
        'note': note,
        'icon': icon,
        'createdAt': createdAt.toIso8601String(),
      };

  factory TxTemplate.fromMap(Map<String, dynamic> m) => TxTemplate(
        id: m['id'] as String,
        name: (m['name'] ?? '') as String,
        title: (m['title'] ?? '') as String,
        amount: (m['amount'] as num?)?.toDouble() ?? 0,
        categoryId: (m['categoryId'] ?? '') as String,
        accountId: (m['accountId'] ?? '') as String,
        type: TxType.values[((m['type'] as num?)?.toInt() ?? 0).clamp(0, TxType.values.length - 1)],
        note: (m['note'] ?? '') as String,
        icon: (m['icon'] ?? 'bolt') as String,
        createdAt: parseDate(m['createdAt']),
      );
}

class ScannerTemplate {
  final String id;
  final String name;
  final String contains;
  final String titleBefore;
  final String titleAfter;
  final String amountBefore;
  final String amountAfter;
  final String categoryId;
  final DateTime createdAt;

  const ScannerTemplate({
    required this.id,
    required this.name,
    required this.contains,
    required this.titleBefore,
    required this.titleAfter,
    required this.amountBefore,
    required this.amountAfter,
    required this.categoryId,
    required this.createdAt,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'contains': contains,
        'titleBefore': titleBefore,
        'titleAfter': titleAfter,
        'amountBefore': amountBefore,
        'amountAfter': amountAfter,
        'categoryId': categoryId,
        'createdAt': createdAt.toIso8601String(),
      };

  factory ScannerTemplate.fromMap(Map<String, dynamic> m) => ScannerTemplate(
        id: m['id'] as String,
        name: (m['name'] ?? '') as String,
        contains: (m['contains'] ?? '') as String,
        titleBefore: (m['titleBefore'] ?? '') as String,
        titleAfter: (m['titleAfter'] ?? '') as String,
        amountBefore: (m['amountBefore'] ?? '') as String,
        amountAfter: (m['amountAfter'] ?? '') as String,
        categoryId: (m['categoryId'] ?? '') as String,
        createdAt: parseDate(m['createdAt']),
      );
}

class ActivityLog {
  final String id;
  final String action;
  final String entity;
  final String entityId;
  final String message;
  final DateTime timestamp;

  const ActivityLog({
    required this.id,
    required this.action,
    required this.entity,
    required this.entityId,
    required this.message,
    required this.timestamp,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'action': action,
        'entity': entity,
        'entityId': entityId,
        'message': message,
        'timestamp': timestamp.toIso8601String(),
      };

  factory ActivityLog.fromMap(Map<String, dynamic> m) => ActivityLog(
        id: m['id'] as String,
        action: (m['action'] ?? '') as String,
        entity: (m['entity'] ?? '') as String,
        entityId: (m['entityId'] ?? '') as String,
        message: (m['message'] ?? '') as String,
        timestamp: parseDate(m['timestamp']),
      );
}

/// Dashboard sections in their default order. Used for Home customization.
const List<String> kHomeSectionKeys = [
  'balance',
  'accounts',
  'figures',
  'safeToSpend',
  'budgets',
  'insights',
  'goals',
  'upcoming',
  'recent',
];

/// How Scan & pay picks the ledger account or category for a payment.
const String kScanPayModeLast = 'last';
const String kScanPayModeFixed = 'fixed';
const String kScanPayModeAsk = 'ask';

/// Bounds and default for the inline Retry / Cancel window shown on Activity
/// after Scan & pay auto-records an expense.
const int kScanPayRetryDefaultSeconds = 60;
const int kScanPayRetryMinSeconds = 15;
const int kScanPayRetryMaxSeconds = 300;
const int kScanPayRetryStepSeconds = 5;

int clampScanPayRetrySeconds(dynamic value) {
  final seconds = value is num ? value.round() : kScanPayRetryDefaultSeconds;
  return seconds.clamp(kScanPayRetryMinSeconds, kScanPayRetryMaxSeconds);
}

/// Short label such as "45 seconds", "1 minute" or "1 min 30 s".
String retryWindowLabel(int seconds) {
  if (seconds < 60) return '$seconds seconds';
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  final minutePart = '$minutes minute${minutes == 1 ? '' : 's'}';
  return rest == 0 ? minutePart : '$minutePart $rest s';
}

String _scanPayMode(dynamic value) {
  final text = value?.toString();
  if (text == kScanPayModeFixed || text == kScanPayModeAsk) return text!;
  return kScanPayModeLast;
}

/// A Scan & pay payment that can still be retried or cancelled from its
/// Activity row. Stored outside the transaction so deleting the expense never
/// leaves a dangling retry link behind.
class UpiAttempt {
  final String txId;
  final String uri;
  final String? packageName;
  final DateTime startedAt;

  const UpiAttempt({
    required this.txId,
    required this.uri,
    required this.packageName,
    required this.startedAt,
  });

  UpiAttempt copyWith({DateTime? startedAt}) => UpiAttempt(
        txId: txId,
        uri: uri,
        packageName: packageName,
        startedAt: startedAt ?? this.startedAt,
      );

  Map<String, Object?> toMap() => {
        'txId': txId,
        'uri': uri,
        'packageName': packageName,
        'startedAt': startedAt.toIso8601String(),
      };

  factory UpiAttempt.fromMap(Map<String, dynamic> m) => UpiAttempt(
        txId: (m['txId'] ?? '') as String,
        uri: (m['uri'] ?? '') as String,
        packageName: m['packageName'] as String?,
        startedAt: parseDate(m['startedAt']),
      );
}

class AppSettings {
  final String themeMode;
  final int accent;
  final bool glass;
  final bool ambient;
  final bool haptics;
  final bool animations;
  final bool hideAmounts;
  final String name;
  final String baseCurrency;
  final String dateFormat;
  final Map<String, double> rates;
  final String? ratesUpdated;
  final bool onboardingDone;
  final bool demoMode;
  final String? pinHash;
  final bool pinEnabled;
  final Map<String, bool> homeSections;
  final List<String> homeSectionOrder;
  final List<String>? homeTotalAccountIds;
  final List<String>? homeStripAccountIds;
  final double budgetAlertThreshold;
  final int firstDayOfWeek;
  final List<String> hiddenAccountIds;
  final bool remindersEnabled;
  final bool remindersPrompted;
  final bool autoPostRecurring;
  final bool biometricEnabled;
  final bool hideInRecents;
  final bool scanPayEnabled;
  final String scanPayAccountMode;
  final String? scanPayAccountId;
  final String scanPayCategoryMode;
  final String? scanPayCategoryId;
  final String? scanPayLastAccountId;
  final String? scanPayLastCategoryId;
  final String? defaultUpiAppPackage;
  final String? defaultUpiAppLabel;
  final Map<String, String> scanPayUpiCategories;
  final Map<String, String> scanPayUpiTitles;
  final int scanPayRetrySeconds;

  /// Version the user dismissed with "Later" on the auto update prompt, and
  /// when they dismissed it (ISO-8601 UTC). Local only, never shared.
  final String? updateSkippedVersion;
  final String? updateSkippedAt;

  const AppSettings({
    this.themeMode = 'system',
    this.accent = 0xFF4FD8B8,
    this.glass = true,
    this.ambient = true,
    this.haptics = true,
    this.animations = true,
    this.hideAmounts = false,
    this.name = '',
    this.baseCurrency = 'USD',
    this.dateFormat = 'MMM d, yyyy',
    this.rates = const {},
    this.ratesUpdated,
    this.onboardingDone = false,
    this.demoMode = false,
    this.pinHash,
    this.pinEnabled = false,
    this.homeSections = const {
      'balance': true,
      'accounts': true,
      'figures': true,
      'safeToSpend': true,
      'budgets': true,
      'insights': true,
      'goals': true,
      'upcoming': true,
      'recent': true,
    },
    this.homeSectionOrder = kHomeSectionKeys,
    this.homeTotalAccountIds,
    this.homeStripAccountIds,
    this.budgetAlertThreshold = 0.8,
    this.firstDayOfWeek = 1,
    this.hiddenAccountIds = const [],
    this.remindersEnabled = true,
    this.remindersPrompted = false,
    this.autoPostRecurring = true,
    this.biometricEnabled = false,
    this.hideInRecents = false,
    this.scanPayEnabled = true,
    this.scanPayAccountMode = kScanPayModeLast,
    this.scanPayAccountId,
    this.scanPayCategoryMode = kScanPayModeLast,
    this.scanPayCategoryId,
    this.scanPayLastAccountId,
    this.scanPayLastCategoryId,
    this.defaultUpiAppPackage,
    this.defaultUpiAppLabel,
    this.scanPayUpiCategories = const {},
    this.scanPayUpiTitles = const {},
    this.scanPayRetrySeconds = kScanPayRetryDefaultSeconds,
    this.updateSkippedVersion,
    this.updateSkippedAt,
  });

  AppSettings copyWith({
    String? themeMode,
    int? accent,
    bool? glass,
    bool? ambient,
    bool? haptics,
    bool? animations,
    bool? hideAmounts,
    String? name,
    String? baseCurrency,
    String? dateFormat,
    Map<String, double>? rates,
    Object? ratesUpdated = kUnset,
    bool? onboardingDone,
    bool? demoMode,
    Object? pinHash = kUnset,
    bool? pinEnabled,
    Map<String, bool>? homeSections,
    List<String>? homeSectionOrder,
    Object? homeTotalAccountIds = kUnset,
    Object? homeStripAccountIds = kUnset,
    double? budgetAlertThreshold,
    int? firstDayOfWeek,
    List<String>? hiddenAccountIds,
    bool? remindersEnabled,
    bool? remindersPrompted,
    bool? autoPostRecurring,
    bool? biometricEnabled,
    bool? hideInRecents,
    bool? scanPayEnabled,
    String? scanPayAccountMode,
    Object? scanPayAccountId = kUnset,
    String? scanPayCategoryMode,
    Object? scanPayCategoryId = kUnset,
    Object? scanPayLastAccountId = kUnset,
    Object? scanPayLastCategoryId = kUnset,
    Object? defaultUpiAppPackage = kUnset,
    Object? defaultUpiAppLabel = kUnset,
    Map<String, String>? scanPayUpiCategories,
    Map<String, String>? scanPayUpiTitles,
    int? scanPayRetrySeconds,
    Object? updateSkippedVersion = kUnset,
    Object? updateSkippedAt = kUnset,
  }) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        accent: accent ?? this.accent,
        glass: glass ?? this.glass,
        ambient: ambient ?? this.ambient,
        haptics: haptics ?? this.haptics,
        animations: animations ?? this.animations,
        hideAmounts: hideAmounts ?? this.hideAmounts,
        name: name ?? this.name,
        baseCurrency: baseCurrency ?? this.baseCurrency,
        dateFormat: dateFormat ?? this.dateFormat,
        rates: rates ?? this.rates,
        ratesUpdated: ratesUpdated == kUnset ? this.ratesUpdated : ratesUpdated as String?,
        onboardingDone: onboardingDone ?? this.onboardingDone,
        demoMode: demoMode ?? this.demoMode,
        pinHash: pinHash == kUnset ? this.pinHash : pinHash as String?,
        pinEnabled: pinEnabled ?? this.pinEnabled,
        homeSections: homeSections ?? this.homeSections,
        homeSectionOrder: homeSectionOrder ?? this.homeSectionOrder,
        homeTotalAccountIds: homeTotalAccountIds == kUnset ? this.homeTotalAccountIds : homeTotalAccountIds as List<String>?,
        homeStripAccountIds: homeStripAccountIds == kUnset ? this.homeStripAccountIds : homeStripAccountIds as List<String>?,
        budgetAlertThreshold: budgetAlertThreshold ?? this.budgetAlertThreshold,
        firstDayOfWeek: firstDayOfWeek ?? this.firstDayOfWeek,
        hiddenAccountIds: hiddenAccountIds ?? this.hiddenAccountIds,
        remindersEnabled: remindersEnabled ?? this.remindersEnabled,
        remindersPrompted: remindersPrompted ?? this.remindersPrompted,
        autoPostRecurring: autoPostRecurring ?? this.autoPostRecurring,
        biometricEnabled: biometricEnabled ?? this.biometricEnabled,
        hideInRecents: hideInRecents ?? this.hideInRecents,
        scanPayEnabled: scanPayEnabled ?? this.scanPayEnabled,
        scanPayAccountMode: _scanPayMode(scanPayAccountMode ?? this.scanPayAccountMode),
        scanPayAccountId: scanPayAccountId == kUnset ? this.scanPayAccountId : scanPayAccountId as String?,
        scanPayCategoryMode: _scanPayMode(scanPayCategoryMode ?? this.scanPayCategoryMode),
        scanPayCategoryId: scanPayCategoryId == kUnset ? this.scanPayCategoryId : scanPayCategoryId as String?,
        scanPayLastAccountId: scanPayLastAccountId == kUnset ? this.scanPayLastAccountId : scanPayLastAccountId as String?,
        scanPayLastCategoryId: scanPayLastCategoryId == kUnset ? this.scanPayLastCategoryId : scanPayLastCategoryId as String?,
        defaultUpiAppPackage: defaultUpiAppPackage == kUnset ? this.defaultUpiAppPackage : defaultUpiAppPackage as String?,
        defaultUpiAppLabel: defaultUpiAppLabel == kUnset ? this.defaultUpiAppLabel : defaultUpiAppLabel as String?,
        scanPayUpiCategories: scanPayUpiCategories ?? this.scanPayUpiCategories,
        scanPayUpiTitles: scanPayUpiTitles ?? this.scanPayUpiTitles,
        scanPayRetrySeconds: clampScanPayRetrySeconds(scanPayRetrySeconds ?? this.scanPayRetrySeconds),
        updateSkippedVersion: updateSkippedVersion == kUnset ? this.updateSkippedVersion : updateSkippedVersion as String?,
        updateSkippedAt: updateSkippedAt == kUnset ? this.updateSkippedAt : updateSkippedAt as String?,
      );

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode,
        'accent': accent,
        'glass': glass,
        'ambient': ambient,
        'haptics': haptics,
        'animations': animations,
        'hideAmounts': hideAmounts,
        'name': name,
        'baseCurrency': baseCurrency,
        'dateFormat': dateFormat,
        'rates': rates,
        'ratesUpdated': ratesUpdated,
        'onboardingDone': onboardingDone,
        'demoMode': demoMode,
        'pinHash': pinHash,
        'pinEnabled': pinEnabled,
        'homeSections': homeSections,
        'homeSectionOrder': homeSectionOrder,
        'homeTotalAccountIds': homeTotalAccountIds,
        'homeStripAccountIds': homeStripAccountIds,
        'budgetAlertThreshold': budgetAlertThreshold,
        'firstDayOfWeek': firstDayOfWeek,
        'hiddenAccountIds': hiddenAccountIds,
        'remindersEnabled': remindersEnabled,
        'remindersPrompted': remindersPrompted,
        'autoPostRecurring': autoPostRecurring,
        'biometricEnabled': biometricEnabled,
        'hideInRecents': hideInRecents,
        'scanPayEnabled': scanPayEnabled,
        'scanPayAccountMode': scanPayAccountMode,
        'scanPayAccountId': scanPayAccountId,
        'scanPayCategoryMode': scanPayCategoryMode,
        'scanPayCategoryId': scanPayCategoryId,
        'scanPayLastAccountId': scanPayLastAccountId,
        'scanPayLastCategoryId': scanPayLastCategoryId,
        'defaultUpiAppPackage': defaultUpiAppPackage,
        'defaultUpiAppLabel': defaultUpiAppLabel,
        'scanPayUpiCategories': scanPayUpiCategories,
        'scanPayUpiTitles': scanPayUpiTitles,
        'scanPayRetrySeconds': scanPayRetrySeconds,
        'updateSkippedVersion': updateSkippedVersion,
        'updateSkippedAt': updateSkippedAt,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) {
    final rawRates = j['rates'];
    final rates = <String, double>{};
    if (rawRates is Map) {
      rawRates.forEach((key, value) {
        if (value is num) rates[key.toString()] = value.toDouble();
      });
    }
    final rawSections = j['homeSections'];
    final sections = <String, bool>{
      'balance': true,
      'accounts': true,
      'figures': true,
      'safeToSpend': true,
      'budgets': true,
      'insights': true,
      'goals': true,
      'upcoming': true,
      'recent': true,
    };
    if (rawSections is Map) {
      rawSections.forEach((key, value) {
        sections[key.toString()] = value == true;
      });
    }
    final order = <String>[];
    for (final key in [..._decodeList(j['homeSectionOrder']), ...kHomeSectionKeys]) {
      if (kHomeSectionKeys.contains(key) && !order.contains(key)) order.add(key);
    }
    return AppSettings(
      themeMode: (j['themeMode'] ?? 'system') as String,
      accent: (j['accent'] as num?)?.toInt() ?? 0xFF4FD8B8,
      glass: j['glass'] != false,
      ambient: j['ambient'] != false,
      haptics: j['haptics'] != false,
      animations: j['animations'] != false,
      hideAmounts: j['hideAmounts'] == true,
      name: (j['name'] ?? '') as String,
      baseCurrency: (j['baseCurrency'] ?? 'USD') as String,
      dateFormat: (j['dateFormat'] ?? 'MMM d, yyyy') as String,
      rates: rates,
      ratesUpdated: j['ratesUpdated'] as String?,
      onboardingDone: j['onboardingDone'] == true,
      demoMode: j['demoMode'] == true,
      pinHash: j['pinHash'] as String?,
      pinEnabled: j['pinEnabled'] == true,
      homeSections: sections,
      homeSectionOrder: order,
      homeTotalAccountIds: j['homeTotalAccountIds'] == null ? null : _decodeList(j['homeTotalAccountIds']),
      homeStripAccountIds: j['homeStripAccountIds'] == null ? null : _decodeList(j['homeStripAccountIds']),
      budgetAlertThreshold: (j['budgetAlertThreshold'] as num?)?.toDouble() ?? 0.8,
      firstDayOfWeek: (j['firstDayOfWeek'] as num?)?.toInt() ?? 1,
      hiddenAccountIds: _decodeList(j['hiddenAccountIds']),
      remindersEnabled: j['remindersEnabled'] != false,
      remindersPrompted: j['remindersPrompted'] == true,
      autoPostRecurring: j['autoPostRecurring'] != false,
      biometricEnabled: j['biometricEnabled'] == true,
      hideInRecents: j['hideInRecents'] == true,
      scanPayEnabled: j['scanPayEnabled'] != false,
      scanPayAccountMode: _scanPayMode(j['scanPayAccountMode']),
      scanPayAccountId: j['scanPayAccountId'] as String?,
      scanPayCategoryMode: _scanPayMode(j['scanPayCategoryMode']),
      scanPayCategoryId: j['scanPayCategoryId'] as String?,
      scanPayLastAccountId: j['scanPayLastAccountId'] as String?,
      scanPayLastCategoryId: j['scanPayLastCategoryId'] as String?,
      defaultUpiAppPackage: j['defaultUpiAppPackage'] as String?,
      defaultUpiAppLabel: j['defaultUpiAppLabel'] as String?,
      scanPayUpiCategories: _decodeStringMap(j['scanPayUpiCategories']),
      scanPayUpiTitles: _decodeStringMap(j['scanPayUpiTitles']),
      scanPayRetrySeconds: clampScanPayRetrySeconds(j['scanPayRetrySeconds'] ?? kScanPayRetryDefaultSeconds),
      updateSkippedVersion: j['updateSkippedVersion'] as String?,
      updateSkippedAt: j['updateSkippedAt'] as String?,
    );
  }
}

class BackupBundle {
  final int version;
  final String exportedAt;
  final List<Account> accounts;
  final List<Category> categories;
  final List<Tx> transactions;
  final List<Budget> budgets;
  final List<Goal> goals;
  final List<SmartTitle> smartTitles;
  final List<TxTemplate> templates;
  final List<ScannerTemplate> scannerTemplates;
  final List<ActivityLog> activity;
  final AppSettings settings;

  const BackupBundle({
    required this.version,
    required this.exportedAt,
    required this.accounts,
    required this.categories,
    required this.transactions,
    required this.budgets,
    required this.goals,
    required this.smartTitles,
    required this.templates,
    required this.scannerTemplates,
    required this.activity,
    required this.settings,
  });

  Map<String, dynamic> toJson() => {
        'app': 'monee',
        'version': version,
        'exportedAt': exportedAt,
        'accounts': accounts.map((e) => e.toMap()).toList(),
        'categories': categories.map((e) => e.toMap()).toList(),
        'transactions': transactions.map((e) => e.toMap()).toList(),
        'budgets': budgets.map((e) => e.toMap()).toList(),
        'goals': goals.map((e) => e.toMap()).toList(),
        'smartTitles': smartTitles.map((e) => e.toMap()).toList(),
        'templates': templates.map((e) => e.toMap()).toList(),
        'scannerTemplates': scannerTemplates.map((e) => e.toMap()).toList(),
        'activity': activity.map((e) => e.toMap()).toList(),
        'settings': settings.toJson(),
      };
}
