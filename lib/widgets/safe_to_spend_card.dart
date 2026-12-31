import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../theme/app_theme.dart';
import 'charts.dart';
import 'ui.dart';

/// Home card with today's safe-to-spend allowance and a 30-day balance
/// forecast preview. Tapping it opens the full cash-flow sheet.
class SafeToSpendCard extends StatelessWidget {
  const SafeToSpendCard({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final hasBudgets = state.hasActiveBudgets;
    final safe = state.safeToSpendToday;
    final forecast = state.forecastBalances(30);
    final end = forecast.isEmpty ? state.totalBalanceBase : forecast.last;
    final hidden = state.settings.hideAmounts;
    final days = state.daysLeftInMonth;
    final left = state.budgetRemainingThisPeriod;
    final bills = state.upcomingUnpaidBeforeMonthEnd;
    final negative = end < 0;

    return GlassCard(
      radius: Radii.lg,
      padding: const EdgeInsets.all(18),
      onTap: () {
        Haptics.tap();
        showCashFlowSheet(context);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: context.colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(Icons.savings_rounded, size: 18, color: context.colors.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Safe to spend', style: context.texts.titleSmall),
                    const SizedBox(height: 1),
                    Text(
                      hasBudgets ? 'Today’s pace after bills still due' : 'Budgets and cash-flow forecast',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 20, color: context.colors.onSurfaceVariant),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: MoneyText(
                    safe,
                    style: context.texts.headlineMedium?.copyWith(
                      fontFamily: 'Sora',
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  hasBudgets ? 'per day · $days day${days == 1 ? '' : 's'} left' : 'set a budget to unlock',
                  style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            hasBudgets
                ? '${state.money(left)} budgeted left this period, less ${state.money(bills)} in bills due this month.'
                : 'Add a budget and Monee works out a daily allowance that still leaves room for bills due this month.',
            style: context.texts.bodySmall?.copyWith(fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: context.hairline),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('30-day forecast', style: context.texts.bodySmall?.copyWith(fontSize: 11.5)),
                    const SizedBox(height: 3),
                    MoneyText(
                      end,
                      style: context.texts.titleMedium?.copyWith(
                        fontFamily: 'Sora',
                        color: negative ? MoneeColors.coral : context.colors.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              if (!hidden)
                SizedBox(
                  width: 128,
                  child: Sparkline(
                    values: forecast,
                    color: negative ? MoneeColors.coral : context.colors.primary,
                    height: 38,
                    strokeWidth: 2,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Opens the cash-flow sheet: daily allowance breakdown plus a 30 or 60 day
/// projection of the balance and the scheduled items driving it.
Future<void> showCashFlowSheet(BuildContext context) {
  var horizon = 30;
  return showGlassSheet<void>(context, (sheetContext) {
    return StatefulBuilder(
      builder: (context, setSheetState) {
        final state = context.watch<AppState>();
        final forecast = state.forecastBalances(horizon);
        final items = state.forecastItems(horizon);
        final safe = state.safeToSpendToday;
        final days = state.daysLeftInMonth;
        final left = state.budgetRemainingThisPeriod;
        final bills = state.upcomingUnpaidBeforeMonthEnd;
        final hasBudgets = state.hasActiveBudgets;
        final hidden = state.settings.hideAmounts;
        final end = forecast.isEmpty ? state.totalBalanceBase : forecast.last;
        var low = forecast.isEmpty ? state.totalBalanceBase : forecast.first;
        for (final value in forecast) {
          if (value < low) low = value;
        }
        final now = DateTime.now();
        final endDate = now.add(Duration(days: horizon));
        final accent = context.colors.primary;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHeader(
              title: 'Cash flow',
              subtitle: 'What you can safely spend today, and where your balance is heading.',
            ),
            GlassCard(
              radius: Radii.lg,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Safe to spend', style: context.texts.bodySmall),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: MoneyText(
                            safe,
                            style: context.texts.displaySmall?.copyWith(
                              fontFamily: 'Sora',
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.6,
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text(
                          hasBudgets ? 'per day · $days day${days == 1 ? '' : 's'} left' : 'no active budgets',
                          style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hasBudgets
                        ? 'Keeps this period’s budgets on track after reserving for unpaid bills due before month end.'
                        : 'Set a budget on the Budgets tab to unlock a daily allowance.',
                    style: context.texts.bodySmall?.copyWith(fontSize: 12, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            GlassCard(
              radius: Radii.lg,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(
                children: [
                  _MetricRow(label: 'Budgets remaining this period', value: state.money(left)),
                  Container(height: 1, color: context.hairline),
                  _MetricRow(label: 'Unpaid bills due this month', value: state.money(bills)),
                  Container(height: 1, color: context.hairline),
                  _MetricRow(label: 'Days left in month', value: '$days'),
                  Container(height: 1, color: context.hairline),
                  _MetricRow(
                    label: 'Lowest projected balance',
                    value: state.money(low),
                    danger: low < 0,
                  ),
                  Container(height: 1, color: context.hairline),
                  _MetricRow(
                    label: 'Projected on ${state.formatDateShort(endDate)}',
                    value: state.money(end),
                    danger: end < 0,
                    strong: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ChoicePill(
                    label: '30 days',
                    icon: Icons.calendar_view_month_rounded,
                    selected: horizon == 30,
                    onTap: () => setSheetState(() => horizon = 30),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoicePill(
                    label: '60 days',
                    icon: Icons.calendar_month_rounded,
                    selected: horizon == 60,
                    onTap: () => setSheetState(() => horizon = 60),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (hidden)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Amounts are hidden. Turn off “Hide amounts” to see the balance forecast.',
                  style: context.texts.bodySmall,
                ),
              )
            else ...[
              Sparkline(values: forecast, color: end < 0 ? MoneeColors.coral : accent, height: 96, strokeWidth: 2.6),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text('Now', style: context.texts.bodySmall?.copyWith(fontSize: 11)),
                  const Spacer(),
                  Text(state.formatDateShort(endDate), style: context.texts.bodySmall?.copyWith(fontSize: 11)),
                ],
              ),
            ],
            const SizedBox(height: 18),
            Text(
              items.isEmpty ? 'Scheduled items' : 'Scheduled items · next ${items.length.clamp(0, 8)}',
              style: context.texts.titleSmall,
            ),
            const SizedBox(height: 8),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'No unpaid bills or recurring payments are scheduled in this window.',
                  style: context.texts.bodySmall,
                ),
              )
            else
              GlassCard(
                radius: Radii.lg,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Column(
                  children: [
                    for (var i = 0; i < items.length.clamp(0, 8).toInt(); i++) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 52,
                              child: Text(
                                state.formatDateShort(items[i].date),
                                style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                items[i].label.trim().isEmpty ? 'Scheduled item' : items[i].label.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.texts.bodyMedium,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              state.signedMoney(items[i].amount),
                              style: context.texts.labelLarge?.copyWith(
                                fontFamily: 'Sora',
                                color: items[i].amount < 0 ? context.colors.onSurface : MoneeColors.mintDeep,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (i != items.length.clamp(0, 8).toInt() - 1) Container(height: 1, color: context.hairline),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 10),
            Text(
              'Forecast includes unpaid items and the next dates of recurring subscriptions, bills and income. Transfers between your own accounts are left out.',
              style: context.texts.bodySmall?.copyWith(fontSize: 11.5, height: 1.45),
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  });
}

class _MetricRow extends StatelessWidget {
  final String label;
  final String value;
  final bool danger;
  final bool strong;

  const _MetricRow({
    required this.label,
    required this.value,
    this.danger = false,
    this.strong = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(child: Text(label, style: context.texts.bodySmall?.copyWith(fontSize: 12.5))),
          const SizedBox(width: 10),
          Text(
            value,
            style: context.texts.labelLarge?.copyWith(
              fontFamily: 'Sora',
              fontWeight: strong ? FontWeight.w700 : FontWeight.w600,
              color: danger ? MoneeColors.coral : context.colors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
