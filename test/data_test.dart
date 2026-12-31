import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:monee/data/currency.dart';
import 'package:monee/data/models.dart';

void main() {
  group('currency data', () {
    test('contains common currencies and fallback rates', () {
      expect(kCurrencies.any((c) => c.code == 'USD'), isTrue);
      expect(kCurrencies.any((c) => c.code == 'INR'), isTrue);
      expect(kFallbackRates['USD'], 1.0);
      expect(kFallbackRates.containsKey('EUR'), isTrue);
      expect(currencySymbol('USD'), r'$');
      expect(currencyName('EUR'), 'Euro (EUR)');
    });
  });

  group('model round trips', () {
    test('AppSettings survives JSON encode/decode', () {
      const settings = AppSettings(
        themeMode: 'dark',
        accent: 0xFF7C5CFF,
        name: 'Alex',
        baseCurrency: 'EUR',
        onboardingDone: true,
        pinEnabled: true,
        pinHash: 'abc',
        budgetAlertThreshold: 0.75,
        firstDayOfWeek: 7,
        homeSections: {
          'budgets': true,
          'insights': false,
          'goals': true,
          'upcoming': false,
        },
      );
      final decoded = AppSettings.fromJson(jsonDecode(jsonEncode(settings.toJson())) as Map<String, dynamic>);
      expect(decoded.themeMode, 'dark');
      expect(decoded.accent, 0xFF7C5CFF);
      expect(decoded.name, 'Alex');
      expect(decoded.baseCurrency, 'EUR');
      expect(decoded.onboardingDone, isTrue);
      expect(decoded.pinEnabled, isTrue);
      expect(decoded.homeSections['insights'], isFalse);
      expect(decoded.budgetAlertThreshold, 0.75);
      expect(decoded.firstDayOfWeek, 7);
    });

    test('AppSettings tolerates unknown and partial JSON', () {
      final decoded = AppSettings.fromJson(const {'onboardingDone': true});
      expect(decoded.onboardingDone, isTrue);
      expect(decoded.baseCurrency, 'USD');
      expect(decoded.rates, isEmpty);
    });

    test('Tx map encoding keeps types, limits and nullable fields', () {
      final now = DateTime(2026, 5, 12, 9, 30);
      final tx = Tx(
        id: 'tx1',
        title: 'Coffee',
        amount: -4.5,
        categoryId: 'cat_coffee',
        accountId: 'acc1',
        note: 'Flat white',
        date: now,
        createdAt: now,
        updatedAt: now,
        isPaid: true,
        type: TxType.expense,
        recurrence: Recurrence.weekly,
        interval: 2,
        endDate: DateTime(2026, 12, 31),
        goalContribution: false,
      );
      final map = tx.toMap();
      expect(map['recurrence'], Recurrence.weekly.index);
      final back = Tx.fromMap(map);
      expect(back.title, 'Coffee');
      expect(back.amount, -4.5);
      expect(back.recurrence, Recurrence.weekly);
      expect(back.interval, 2);
      expect(back.endDate, DateTime(2026, 12, 31));
      expect(back.isPaid, isTrue);
      expect(back.goalId, isNull);

      final copied = tx.copyWith(goalId: 'goal1');
      expect(copied.goalId, 'goal1');
      expect(copied.copyWith(goalId: null).goalId, isNull);
    });

    test('Budget map preserves category limits', () {
      final budget = Budget(
        id: 'b1',
        name: 'Monthly',
        amount: 1500,
        period: BudgetPeriod.monthly,
        startDate: DateTime(2026, 1, 1),
        categoryIds: const ['cat_food', 'cat_home'],
        categoryLimits: const {'cat_food': 400, 'cat_home': 700},
        color: 0xFF4FD8B8,
        icon: 'essentials',
        pinned: true,
        archived: false,
        rollover: true,
        createdAt: DateTime(2026, 1, 1),
      );
      final back = Budget.fromMap(budget.toMap());
      expect(back.categoryLimits['cat_food'], 400);
      expect(back.categoryLimits['cat_home'], 700);
      expect(back.rollover, isTrue);
      expect(back.period, BudgetPeriod.monthly);
      expect(back.copyWith(categoryLimits: null).categoryLimits, budget.categoryLimits);
    });

    test('Goal contributions keep type and optional target date', () {
      final goal = Goal(
        id: 'g1',
        name: 'Trip',
        target: 2000,
        type: GoalType.savings,
        targetDate: DateTime(2027, 6, 1),
        color: 0xFF7C5CFF,
        icon: 'flight',
        note: 'Japan',
        pinned: true,
        archived: false,
        createdAt: DateTime(2026, 2, 2),
      );
      final back = Goal.fromMap(goal.toMap());
      expect(back.name, 'Trip');
      expect(back.type, GoalType.savings);
      expect(back.targetDate, DateTime(2027, 6, 1));
      expect(back.copyWith(targetDate: null).targetDate, isNull);
    });
  });

  group('enum labels', () {
    test('expose readable labels', () {
      expect(TxType.expense.label, 'Expense');
      expect(TxType.transfer.label, 'Transfer');
      expect(Recurrence.yearly.label, 'Yearly');
      expect(BudgetPeriod.weekly.label, 'Weekly');
      expect(GoalType.borrowing.addLabel, 'Repay');
      expect(TxType.subscription.isSpecial, isTrue);
      expect(TxType.expense.isSpecial, isFalse);
    });
  });
}
