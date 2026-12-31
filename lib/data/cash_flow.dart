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
