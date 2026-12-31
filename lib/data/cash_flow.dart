import 'models.dart';

/// One scheduled money movement used by the cash-flow forecast.
class CashFlowItem {
  final DateTime date;
  final double amount;
  final String label;

  const CashFlowItem({required this.date, required this.amount, required this.label});
}

/// Daily allowance that keeps the month's budgets on track after reserving for
/// unpaid bills still due before the month ends.
double dailySafeToSpend({
  required double budgetRemaining,
  required double upcomingBills,
  required int daysLeft,
}) {
  final left = budgetRemaining - upcomingBills;
  if (left <= 0) return 0;
  if (daysLeft <= 0) return left;
  return left / daysLeft;
}

/// One active budget's allowance for its own current period.
class BudgetAllowance {
  final String budgetId;
  final String name;
  final BudgetPeriod period;
  final double budgetRemaining;
  final double billsDue;
  final int daysLeft;
  final double daily;

  const BudgetAllowance({
    required this.budgetId,
    required this.name,
    required this.period,
    required this.budgetRemaining,
    required this.billsDue,
    required this.daysLeft,
    required this.daily,
  });

  /// Leftover money, ignoring overspent budgets that would otherwise drag
  /// other budgets down.
  double get available => budgetRemaining > 0 ? budgetRemaining : 0;
}

/// Builds one budget's daily allowance from its own current period, reserving
/// only unpaid bills that match the budget and fall inside that period.
BudgetAllowance computeBudgetAllowance({
  required String budgetId,
  required String name,
  required BudgetPeriod period,
  required double budgetRemaining,
  required double billsDue,
  required int daysLeft,
}) {
  final available = budgetRemaining > 0 ? budgetRemaining : 0.0;
  return BudgetAllowance(
    budgetId: budgetId,
    name: name,
    period: period,
    budgetRemaining: budgetRemaining,
    billsDue: billsDue,
    daysLeft: daysLeft,
    daily: dailySafeToSpend(
      budgetRemaining: available,
      upcomingBills: billsDue,
      daysLeft: daysLeft,
    ),
  );
}

/// Sums each budget's own daily allowance (for example a weekly budget's
/// allowance plus a monthly budget's allowance).
double totalDailyAllowance(Iterable<BudgetAllowance> entries) {
  var total = 0.0;
  for (final entry in entries) {
    total += entry.daily;
  }
  return total;
}

/// Number of days from [today] through the day before [end], counting today.
/// Returns 0 when today is outside [start, end).
int daysLeftInPeriod({
  required DateTime start,
  required DateTime end,
  required DateTime today,
}) {
  final day = DateTime(today.year, today.month, today.day);
  final s = DateTime(start.year, start.month, start.day);
  final e = DateTime(end.year, end.month, end.day);
  if (day.isBefore(s) || !day.isBefore(e)) return 0;
  final left = e.difference(day).inDays;
  return left < 1 ? 1 : left;
}

/// Projects the balance for today and each of the following [days] days.
///
/// [items] contains signed amounts (negative for bills) scheduled from today
/// onward. The first point is today's closing balance after anything scheduled
/// for today; every following point closes one more day.
List<double> buildForecastBalances({
  required double startingBalance,
  required DateTime today,
  required int days,
  required List<CashFlowItem> items,
}) {
  final start = DateTime(today.year, today.month, today.day);
  var running = startingBalance;
  for (final item in items) {
    final day = DateTime(item.date.year, item.date.month, item.date.day);
    if (!day.isAfter(start)) running += item.amount;
  }
  final points = <double>[running];
  for (var d = 1; d <= days; d++) {
    final day = DateTime(start.year, start.month, start.day + d);
    for (final item in items) {
      final itemDay = DateTime(item.date.year, item.date.month, item.date.day);
      if (itemDay == day) running += item.amount;
    }
    points.add(running);
  }
  return points;
}
