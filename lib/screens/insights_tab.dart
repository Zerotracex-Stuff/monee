import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';
import '../widgets/ui.dart';

enum _InsightPeriod { week, month, quarter, year }

extension on _InsightPeriod {
  String get label => switch (this) {
        _InsightPeriod.week => 'Week',
        _InsightPeriod.month => 'Month',
        _InsightPeriod.quarter => 'Quarter',
        _InsightPeriod.year => 'Year',
      };
}

class InsightsTab extends StatefulWidget {
  const InsightsTab({super.key});

  @override
  State<InsightsTab> createState() => _InsightsTabState();
}

class _InsightsTabState extends State<InsightsTab> {
  _InsightPeriod _period = _InsightPeriod.month;
  int _offset = 0;

  DateTimeRange _rangeFor(AppState state, DateTime now, _InsightPeriod period, int offset) {
    switch (period) {
      case _InsightPeriod.week:
        final today = state.dateOnly(now);
        final offsetDays = (today.weekday - state.settings.firstDayOfWeek) % 7;
        final start = today.subtract(Duration(days: offsetDays + 7 * offset));
        return DateTimeRange(start: start, end: start.add(const Duration(days: 7)));
      case _InsightPeriod.month:
        final start = DateTime(now.year, now.month + offset, 1);
        return DateTimeRange(start: start, end: DateTime(start.year, start.month + 1, 1));
      case _InsightPeriod.quarter:
        final q = ((now.month - 1) ~/ 3) + 1;
        final start = DateTime(now.year, (q - 1) * 3 + 1 + offset * 3, 1);
        return DateTimeRange(start: start, end: DateTime(start.year, start.month + 3, 1));
      case _InsightPeriod.year:
        final start = DateTime(now.year + offset, 1, 1);
        return DateTimeRange(start: start, end: DateTime(start.year + 1, 1, 1));
    }
  }

  String _rangeLabel(AppState state, DateTimeRange range, _InsightPeriod period) {
    switch (period) {
      case _InsightPeriod.week:
        return '${state.formatDateShort(range.start)} – ${state.formatDateShort(range.end.subtract(const Duration(days: 1)))}';
      case _InsightPeriod.month:
        return state.formatMonthYear(range.start);
      case _InsightPeriod.quarter:
        final q = ((range.start.month - 1) ~/ 3) + 1;
        return 'Q$q ${range.start.year}';
      case _InsightPeriod.year:
        return '${range.start.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final now = DateTime.now();
    final range = _rangeFor(state, now, _period, _offset);
    final base = state.settings.baseCurrency;

    var income = 0.0;
    var expense = 0.0;
    final byCategory = <String, double>{};
    final daily = <DateTime, double>{};
    final txInRange = <Tx>[];
    Tx? biggest;

    for (final tx in state.transactions) {
      if (tx.type == TxType.transfer || tx.categoryId == kBalanceCategory) continue;
      if (tx.date.isBefore(range.start) || !tx.date.isBefore(range.end)) continue;
      if (!tx.isPaid) continue;
      final currency = state.accountById(tx.accountId)?.currency ?? base;
      final amount = state.toBase(tx.amount, currency);
      if (amount >= 0) {
        income += amount;
      } else {
        final spend = -amount;
        expense += spend;
        final cat = state.topCategoryId(tx.categoryId);
        byCategory[cat] = (byCategory[cat] ?? 0) + spend;
        final day = state.dateOnly(tx.date);
        daily[day] = (daily[day] ?? 0) + spend;
        if (biggest == null || spend > -state.toBase(biggest.amount, state.accountById(biggest.accountId)?.currency ?? base)) {
          biggest = tx;
        }
      }
      txInRange.add(tx);
    }

    // Previous period comparison
    final prevRange = _rangeFor(state, range.start.subtract(const Duration(days: 1)), _period, 0);
    var prevExpense = 0.0;
    for (final tx in state.transactions) {
      if (!tx.isPaid || tx.type == TxType.transfer || tx.categoryId == kBalanceCategory || tx.amount >= 0) continue;
      if (tx.date.isBefore(prevRange.start) || !tx.date.isBefore(prevRange.end)) continue;
      prevExpense += state.toBase(-tx.amount, state.accountById(tx.accountId)?.currency ?? base);
    }
    final expenseChange = prevExpense > 0 ? (expense - prevExpense) / prevExpense : null;
    final net = income - expense;
    final savingsRate = income > 0 ? net / income : 0.0;

    // Chart buckets
    final bucketCount = switch (_period) {
      _InsightPeriod.week => 7,
      _InsightPeriod.month => 5,
      _InsightPeriod.quarter => 6,
      _InsightPeriod.year => 12,
    };
    final incomeSeries = List<double>.filled(bucketCount, 0);
    final expenseSeries = List<double>.filled(bucketCount, 0);
    final labels = <String>[];
    final totalDays = range.end.difference(range.start).inDays;
    final step = totalDays / bucketCount;
    for (var i = 0; i < bucketCount; i++) {
      final bucketStart = range.start.add(Duration(days: (i * step).floor()));
      if (_period == _InsightPeriod.week) {
        labels.add(['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][(bucketStart.weekday - 1) % 7]);
      } else if (_period == _InsightPeriod.month) {
        labels.add('${bucketStart.day}');
      } else if (_period == _InsightPeriod.quarter) {
        labels.add('W${i + 1}');
      } else {
        labels.add(['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'][bucketStart.month - 1]);
      }
    }
    for (final tx in state.transactions) {
      if (!tx.isPaid || tx.type == TxType.transfer || tx.categoryId == kBalanceCategory) continue;
      if (tx.date.isBefore(range.start) || !tx.date.isBefore(range.end)) continue;
      final idx = ((tx.date.difference(range.start).inDays / step).floor()).clamp(0, bucketCount - 1);
      final amount = state.toBase(tx.amount, state.accountById(tx.accountId)?.currency ?? base);
      if (amount >= 0) {
        incomeSeries[idx] += amount;
      } else {
        expenseSeries[idx] += -amount;
      }
    }

    final sortedCategories = byCategory.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final palette = MoneeColors.palette;
    final donutData = <DonutDatum>[];
    for (var i = 0; i < sortedCategories.length; i++) {
      final entry = sortedCategories[i];
      final color = Color(state.categoryById(entry.key)?.color ?? palette[i % palette.length].toARGB32());
      donutData.add(DonutDatum(label: state.categoryById(entry.key)?.name ?? 'Other', value: entry.value, color: color));
    }

    // Daily spend series for the selected year (for the heatmap: trailing 16 weeks up to range end or today)
    final heatmapDaily = <DateTime, double>{};
    for (final tx in state.transactions) {
      if (!tx.isPaid || tx.type == TxType.transfer || tx.categoryId == kBalanceCategory || tx.amount >= 0) continue;
      final day = state.dateOnly(tx.date);
      heatmapDaily[day] = (heatmapDaily[day] ?? 0) + state.toBase(-tx.amount, state.accountById(tx.accountId)?.currency ?? base);
    }

    final activeDays = daily.length;
    final avgPerDay = activeDays > 0 ? expense / activeDays : 0.0;
    final canGoForward = _offset < 0;

    return ListView(
      padding: EdgeInsets.fromLTRB(20, context.topInset + 10, 20, kDockClearance + context.bottomInset + 28),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Insights', style: context.texts.displaySmall),
                  const SizedBox(height: 2),
                  Text('Patterns behind your money', style: context.texts.bodySmall),
                ],
              ),
            ),
            GlassIconButton(
              icon: Icons.share_rounded,
              tooltip: 'Summary',
              onTap: () => _showSummary(context, state, range, income, expense, sortedCategories),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Period chips
        GlassCard(
          radius: 18,
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              for (final p in _InsightPeriod.values)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      Haptics.tap();
                      setState(() {
                        _period = p;
                        _offset = 0;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _period == p ? context.colors.primary : Colors.transparent,
                        borderRadius: BorderRadius.circular(Radii.sm),
                      ),
                      child: Text(
                        p.label,
                        textAlign: TextAlign.center,
                        style: context.texts.labelMedium?.copyWith(
                          color: _period == p ? context.colors.onPrimary : context.colors.onSurfaceVariant,
                          fontWeight: _period == p ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Range navigator
        Row(
          children: [
            GlassIconButton(icon: Icons.chevron_left_rounded, size: 38, iconSize: 20, onTap: () => setState(() => _offset--)),
            Expanded(
              child: Column(
                children: [
                  Text(_rangeLabel(state, range, _period), style: context.texts.titleMedium, textAlign: TextAlign.center),
                  Text(
                    _offset == 0 ? 'Current ${_period.label.toLowerCase()}' : 'Past ${_period.label.toLowerCase()}',
                    style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            GlassIconButton(
              icon: Icons.chevron_right_rounded,
              size: 38,
              iconSize: 20,
              onTap: canGoForward ? () => setState(() => _offset++) : null,
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Summary card
        GlassCard(
          radius: 28,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _SummaryStat(
                      label: 'Income',
                      icon: Icons.south_west_rounded,
                      color: MoneeColors.mintDeep,
                      child: MoneyText(income, compact: true, style: context.texts.titleLarge?.copyWith(fontFamily: 'Sora')),
                    ),
                  ),
                  Container(width: 1, height: 42, color: context.colors.outline.withValues(alpha: 0.3)),
                  Expanded(
                    child: _SummaryStat(
                      label: 'Spending',
                      icon: Icons.north_east_rounded,
                      color: MoneeColors.coral,
                      child: MoneyText(expense, compact: true, style: context.texts.titleLarge?.copyWith(fontFamily: 'Sora')),
                    ),
                  ),
                  Container(width: 1, height: 42, color: context.colors.outline.withValues(alpha: 0.3)),
                  Expanded(
                    child: _SummaryStat(
                      label: 'Net',
                      icon: Icons.balance_rounded,
                      color: net >= 0 ? MoneeColors.mintDeep : MoneeColors.coral,
                      child: MoneyText(
                        net,
                        compact: true,
                        signed: true,
                        style: context.texts.titleLarge?.copyWith(
                          fontFamily: 'Sora',
                          color: net >= 0 ? MoneeColors.mintDeep : MoneeColors.coral,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (expenseChange != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: (expenseChange <= 0 ? MoneeColors.mint : MoneeColors.amber).withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        expenseChange <= 0 ? Icons.trending_down_rounded : Icons.trending_up_rounded,
                        size: 18,
                        color: expenseChange <= 0 ? MoneeColors.mintDeep : MoneeColors.amber,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          expenseChange <= 0
                              ? 'Spending is ${(expenseChange.abs() * 100).round()}% lower than the previous ${_period.label.toLowerCase()}.'
                              : 'Spending is ${(expenseChange * 100).round()}% higher than the previous ${_period.label.toLowerCase()}.',
                          style: context.texts.bodySmall?.copyWith(fontSize: 12, color: context.colors.onSurface),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        // Cash flow chart
        SectionHeader(title: 'Cash flow', subtitle: 'Income vs spending over the ${_period.label.toLowerCase()}'),
        GlassCard(
          radius: 26,
          padding: const EdgeInsets.fromLTRB(12, 18, 12, 10),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _LegendDot(color: MoneeColors.mint, label: 'Income'),
                  const SizedBox(width: 18),
                  _LegendDot(color: MoneeColors.pink, label: 'Spending'),
                ],
              ),
              const SizedBox(height: 10),
              CashFlowChart(income: incomeSeries, expense: expenseSeries, labels: labels),
            ],
          ),
        ),

        // Donut + categories
        SectionHeader(title: 'Where money went', subtitle: expense > 0 ? '${sortedCategories.length} categor${sortedCategories.length == 1 ? 'y' : 'ies'} used' : 'No spending in this period'),
        GlassCard(
          radius: 26,
          padding: const EdgeInsets.all(18),
          child: donutData.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Column(
                    children: [
                      Icon(Icons.donut_large_rounded, size: 36, color: context.colors.onSurfaceVariant),
                      const SizedBox(height: 10),
                      Text('Nothing spent yet', style: context.texts.titleSmall),
                      const SizedBox(height: 4),
                      Text('Expenses in the selected period will show up here.', style: context.texts.bodySmall, textAlign: TextAlign.center),
                    ],
                  ),
                )
              : Column(
                  children: [
                    DonutChart(
                      data: donutData,
                      size: 196,
                      strokeWidth: 24,
                      trackColor: context.colors.onSurfaceVariant.withValues(alpha: 0.10),
                      center: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('SPENT', style: context.texts.labelSmall?.copyWith(fontSize: 10, letterSpacing: 1.0)),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: MoneyText(expense, compact: true, style: context.texts.headlineSmall?.copyWith(fontFamily: 'Sora')),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    for (var i = 0; i < math.min(sortedCategories.length, 8); i++) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Container(
                              width: 11,
                              height: 11,
                              decoration: BoxDecoration(color: donutData[i].color, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                donutData[i].label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.texts.bodyMedium?.copyWith(color: context.colors.onSurface),
                              ),
                            ),
                            Text(
                              '${expense > 0 ? ((sortedCategories[i].value / expense) * 100).round() : 0}%',
                              style: context.texts.bodySmall?.copyWith(fontSize: 12),
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: MoneyText(
                                  sortedCategories[i].value,
                                  compact: true,
                                  style: context.texts.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (sortedCategories.length > 8)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          '+ ${sortedCategories.length - 8} smaller categories',
                          style: context.texts.bodySmall,
                        ),
                      ),
                  ],
                ),
        ),

        // Spending by bucket bars
        SectionHeader(title: 'Spending rhythm', subtitle: 'How spending is spread across the ${_period.label.toLowerCase()}'),
        GlassCard(
          radius: 26,
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 10),
          child: SpendingBarChart(
            values: expenseSeries,
            labels: labels,
            color: context.colors.primary,
            height: 170,
          ),
        ),

        // Heatmap
        SectionHeader(title: 'Spending heatmap', subtitle: 'Last 16 weeks · tap a cell is not needed, darker means more'),
        GlassCard(
          radius: 26,
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              SpendingHeatmap(
                dailySpend: heatmapDaily,
                weeks: 16,
                color: context.colors.primary,
                formatAmount: (v) => state.money(v),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('Less', style: context.texts.bodySmall?.copyWith(fontSize: 10.5)),
                  const SizedBox(width: 6),
                  for (var i = 0; i < 5; i++) ...[
                    Container(
                      width: 11,
                      height: 11,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: context.colors.primary.withValues(alpha: 0.12 + i * 0.20),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ],
                  const SizedBox(width: 6),
                  Text('More', style: context.texts.bodySmall?.copyWith(fontSize: 10.5)),
                ],
              ),
            ],
          ),
        ),

        // Stats grid
        SectionHeader(title: 'Numbers that matter', subtitle: 'Quick highlights for the selected period'),
        Row(
          children: [
            Expanded(
              child: _HighlightTile(
                icon: Icons.calendar_today_rounded,
                color: MoneeColors.sky,
                label: 'Avg / active day',
                value: state.compactMoney(avgPerDay),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _HighlightTile(
                icon: Icons.percent_rounded,
                color: MoneeColors.mintDeep,
                label: 'Savings rate',
                value: '${(savingsRate * 100).round()}%',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _HighlightTile(
                icon: Icons.receipt_long_rounded,
                color: MoneeColors.indigo,
                label: 'Transactions',
                value: '${txInRange.length}',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _HighlightTile(
                icon: Icons.local_fire_department_rounded,
                color: MoneeColors.coral,
                label: 'Biggest expense',
                value: biggest == null
                    ? '—'
                    : state.compactMoney(-state.toBase(biggest.amount, state.accountById(biggest.accountId)?.currency ?? base)),
              ),
            ),
          ],
        ),
        if (biggest != null) ...[
          const SizedBox(height: 12),
          GlassCard(
            radius: 22,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CategoryAvatar(categoryId: biggest.categoryId, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Largest single expense', style: context.texts.bodySmall?.copyWith(fontSize: 11.5)),
                      const SizedBox(height: 2),
                      Text(
                        biggest.title.isEmpty ? state.categoryName(biggest.categoryId) : biggest.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.texts.titleSmall,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    MoneyText(
                      biggest.amount,
                      absolute: true,
                      style: context.texts.titleSmall?.copyWith(fontFamily: 'Sora', fontWeight: FontWeight.w800),
                    ),
                    Text(state.formatDateShort(biggest.date), style: context.texts.bodySmall?.copyWith(fontSize: 11)),
                  ],
                ),
              ],
            ),
          ),
        ],

        // Accounts snapshot
        SectionHeader(title: 'Accounts', subtitle: 'Current balances converted to ${state.settings.baseCurrency}'),
        GlassCard(
          radius: 26,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            children: [
              for (var i = 0; i < state.accounts.where((a) => !a.archived).length; i++) ...[
                Builder(
                  builder: (context) {
                    final account = state.accounts.where((a) => !a.archived).toList()[i];
                    final balance = state.accountBalance(account.id);
                    final baseBalance = state.toBase(balance, account.currency);
                    final share = state.totalBalanceBase.abs() > 0 ? baseBalance.abs() / state.totalBalanceBase.abs() : 0.0;
                    final color = Color(account.color);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(iconFor(account.icon), size: 20, color: color),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(account.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.texts.titleSmall),
                                const SizedBox(height: 5),
                                MoneeProgressBar(
                                  value: share,
                                  color: color,
                                  height: 5,
                                  trackColor: color.withValues(alpha: context.isDark ? 0.14 : 0.10),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 140),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: MoneyText(balance, currency: account.currency, compact: true, style: context.texts.titleSmall?.copyWith(fontFamily: 'Sora')),
                                ),
                                Text('${(share * 100).round()}% of total', style: context.texts.bodySmall?.copyWith(fontSize: 10.5)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                if (i != state.accounts.where((a) => !a.archived).length - 1)
                  Divider(color: context.colors.outline.withValues(alpha: 0.18), height: 1),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showSummary(
    BuildContext context,
    AppState state,
    DateTimeRange range,
    double income,
    double expense,
    List<MapEntry<String, double>> categories,
  ) async {
    final lines = <String>[
      'Monee summary · ${_rangeLabel(state, range, _period)}',
      'Income: ${state.money(income)}',
      'Spending: ${state.money(expense)}',
      'Net: ${state.signedMoney(income - expense)}',
      'Transactions: ${state.txsInRange(range.start, range.end).length}',
      if (categories.isNotEmpty) '',
      if (categories.isNotEmpty) 'Top categories:',
      for (final c in categories.take(5)) '• ${state.categoryName(c.key)}: ${state.money(c.value)}',
    ];
    await showGlassSheet<void>(context, (sheetContext) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: 'Summary', subtitle: _rangeLabel(state, range, _period)),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: sheetContext.softSurface,
              borderRadius: BorderRadius.circular(18),
            ),
            child: SelectableText(
              lines.join('\n'),
              style: sheetContext.texts.bodyMedium?.copyWith(height: 1.6, color: sheetContext.colors.onSurface),
            ),
          ),
          const SizedBox(height: 16),
          SoftButton(label: 'Close', onPressed: () => Navigator.pop(sheetContext)),
        ],
      );
    });
  }
}

class _SummaryStat extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final Widget child;

  const _SummaryStat({required this.label, required this.icon, required this.color, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Text(label, style: context.texts.labelSmall?.copyWith(fontSize: 11)),
          ],
        ),
        const SizedBox(height: 7),
        FittedBox(fit: BoxFit.scaleDown, child: child),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: context.texts.bodySmall?.copyWith(fontSize: 12)),
      ],
    );
  }
}

class _HighlightTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _HighlightTile({required this.icon, required this.color, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 19, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.texts.bodySmall?.copyWith(fontSize: 11)),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: context.texts.titleMedium?.copyWith(fontFamily: 'Sora', fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
