import 'package:flutter_test/flutter_test.dart';
import 'package:monee/data/app_state.dart';
import 'package:monee/data/cash_flow.dart';
import 'package:monee/data/message_parser.dart';
import 'package:monee/data/models.dart';
import 'package:monee/data/reminder_service.dart';

void main() {
  test('daily safe to spend reserves upcoming bills and splits across days', () {
    expect(dailySafeToSpend(budgetRemaining: 900, upcomingBills: 300, daysLeft: 10), 60);
    expect(dailySafeToSpend(budgetRemaining: 200, upcomingBills: 300, daysLeft: 10), 0);
    expect(dailySafeToSpend(budgetRemaining: 500, upcomingBills: 0, daysLeft: 0), 500);
  });

  test('days left in period counts today and stops at the period end', () {
    final today = DateTime(2026, 3, 11);
    expect(
      daysLeftInPeriod(start: DateTime(2026, 3, 9), end: DateTime(2026, 3, 16), today: today),
      5,
    );
    expect(
      daysLeftInPeriod(start: DateTime(2026, 3, 9), end: DateTime(2026, 3, 16), today: DateTime(2026, 3, 15)),
      1,
    );
    expect(
      daysLeftInPeriod(start: DateTime(2026, 3, 9), end: DateTime(2026, 3, 16), today: DateTime(2026, 3, 16)),
      0,
    );
    expect(
      daysLeftInPeriod(start: DateTime(2026, 3, 1), end: DateTime(2026, 4, 1), today: DateTime(2026, 3, 30)),
      2,
    );
  });

  test('budget allowance follows each budget period and sums across periods', () {
    final weekly = computeBudgetAllowance(
      budgetId: 'w',
      name: 'Groceries',
      period: BudgetPeriod.weekly,
      budgetRemaining: 500,
      billsDue: 100,
      daysLeft: 5,
    );
    expect(weekly.available, 500);
    expect(weekly.daily, 80);

    final monthly = computeBudgetAllowance(
      budgetId: 'm',
      name: 'Rent & bills',
      period: BudgetPeriod.monthly,
      budgetRemaining: 1200,
      billsDue: 300,
      daysLeft: 10,
    );
    expect(monthly.daily, 90);
    expect(totalDailyAllowance([weekly, monthly]), 170);

    final overspent = computeBudgetAllowance(
      budgetId: 'o',
      name: 'Coffee',
      period: BudgetPeriod.weekly,
      budgetRemaining: -40,
      billsDue: 0,
      daysLeft: 4,
    );
    expect(overspent.available, 0);
    expect(overspent.daily, 0);
  });

  test('transaction exclude from budget flag round trips', () {
    final now = DateTime(2026, 3, 11, 9, 30);
    final tx = Tx(
      id: 't1',
      title: 'Reimbursed dinner',
      amount: -40,
      categoryId: 'food',
      accountId: 'a1',
      note: '',
      date: now,
      createdAt: now,
      updatedAt: now,
      isPaid: true,
      type: TxType.expense,
      recurrence: Recurrence.none,
      interval: 1,
      goalContribution: false,
      excludeFromBudget: true,
    );
    final restored = Tx.fromMap(tx.toMap());
    expect(restored.excludeFromBudget, isTrue);
    expect(tx.copyWith(excludeFromBudget: false).excludeFromBudget, isFalse);
    final legacy = Map<String, dynamic>.from(tx.toMap())..remove('excludeFromBudget');
    expect(Tx.fromMap(legacy).excludeFromBudget, isFalse);
  });

  test('forecast applies items on their day including today', () {
    final today = DateTime(2026, 3, 10);
    final points = buildForecastBalances(
      startingBalance: 1000,
      today: today,
      days: 3,
      items: [
        CashFlowItem(date: DateTime(2026, 3, 10, 18), amount: -100, label: 'Today'),
        CashFlowItem(date: DateTime(2026, 3, 12), amount: -250, label: 'Later'),
        CashFlowItem(date: DateTime(2026, 3, 20), amount: 500, label: 'Outside'),
      ],
    );
    expect(points, [900, 900, 650, 650]);
  });

  test('bank message parser reads amount, direction and merchant', () {
    final state = AppState();
    final spent = parseBankMessage(state, 'Rs 450.00 debited at Starbucks');
    expect(spent.amount, 450);
    expect(spent.isIncome, isFalse);
    expect(spent.title, contains('Starbucks'));
    final received = parseBankMessage(state, 'INR 2500 credited from Salary');
    expect(received.amount, 2500);
    expect(received.isIncome, isTrue);
    final empty = parseBankMessage(state, '   ');
    expect(empty.amount, isNull);
  });

  test('reminder ids are stable and fit in 31 bits', () {
    final a = reminderIdFor('rent@2026-03-10');
    final b = reminderIdFor('rent@2026-03-10');
    expect(a, b);
    expect(a, inInclusiveRange(0, 0x7fffffff));
    expect(reminderIdFor('rent@2026-04-10'), isNot(a));
  });

  test('reminder payload maps to the native fields', () {
    final when = DateTime(2026, 3, 10, 9);
    const key = 'rent';
    final reminder = BillReminder(id: 7, title: 'Rent', body: 'Due tomorrow', when: when, key: key);
    final map = reminder.toMap();
    expect(map['id'], 7);
    expect(map['title'], 'Rent');
    expect(map['body'], 'Due tomorrow');
    expect(map['when'], when.millisecondsSinceEpoch);
  });

  test('new settings flags round trip through JSON', () {
    const settings = AppSettings(
      remindersEnabled: false,
      autoPostRecurring: false,
      biometricEnabled: true,
      hideInRecents: true,
    );
    final restored = AppSettings.fromJson(settings.toJson());
    expect(restored.remindersEnabled, isFalse);
    expect(restored.autoPostRecurring, isFalse);
    expect(restored.biometricEnabled, isTrue);
    expect(restored.hideInRecents, isTrue);
    expect(restored.homeSections['safeToSpend'], isTrue);
    expect(restored.remindersPrompted, isFalse);
    expect(settings.remindersPrompted, isFalse);
  });

  test('home customization order and account picks round trip through JSON', () {
    const settings = AppSettings(
      homeSectionOrder: ['recent', 'balance', 'budgets'],
      homeTotalAccountIds: ['a1'],
      homeStripAccountIds: [],
    );
    final restored = AppSettings.fromJson(settings.toJson());
    expect(restored.homeSectionOrder.sublist(0, 3), ['recent', 'balance', 'budgets']);
    expect(restored.homeSectionOrder.length, kHomeSectionKeys.length);
    expect(restored.homeSectionOrder.toSet(), kHomeSectionKeys.toSet());
    expect(restored.homeTotalAccountIds, ['a1']);
    expect(restored.homeStripAccountIds, isEmpty);
    expect(restored.homeSections['accounts'], isTrue);
    expect(restored.homeSections['recent'], isTrue);
    expect(settings.copyWith(homeTotalAccountIds: null).homeTotalAccountIds, isNull);
    final oldSettings = AppSettings.fromJson({'onboardingDone': true});
    expect(oldSettings.homeSectionOrder, kHomeSectionKeys);
    expect(oldSettings.homeTotalAccountIds, isNull);
    expect(oldSettings.homeStripAccountIds, isNull);
    expect(oldSettings.homeSections['balance'], isTrue);
  });
}
