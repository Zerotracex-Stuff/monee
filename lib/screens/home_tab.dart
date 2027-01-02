import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';
import '../widgets/recede_route.dart';
import '../widgets/safe_to_spend_card.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/ui.dart';
import 'accounts_screen.dart';
import 'budget_detail.dart';
import 'goals_screen.dart';
import 'home_customize_screen.dart';
import 'scan_pay_flow.dart';
import 'transaction_detail.dart';

class HomeTab extends StatelessWidget {
  final ValueChanged<int>? onOpenTab;
  const HomeTab({super.key, this.onOpenTab});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final settings = state.settings;
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final nextMonth = DateTime(now.year, now.month + 1, 1);
    final prevMonthStart = DateTime(now.year, now.month - 1, 1);

    var income = 0.0;
    var expense = 0.0;
    var prevExpense = 0.0;
    final categoryTotals = <String, double>{};
    for (final tx in state.transactions) {
      if (!tx.isPaid || tx.type == TxType.transfer || tx.categoryId == kBalanceCategory) continue;
      final currency = state.accountById(tx.accountId)?.currency ?? settings.baseCurrency;
      final base = state.toBase(tx.amount, currency);
      if (!tx.date.isBefore(monthStart) && tx.date.isBefore(nextMonth)) {
        if (base >= 0) {
          income += base;
        } else {
          expense += -base;
          final top = state.topCategoryId(tx.categoryId);
          categoryTotals[top] = (categoryTotals[top] ?? 0) + -base;
        }
      } else if (!tx.date.isBefore(prevMonthStart) && tx.date.isBefore(monthStart)) {
        if (base < 0) prevExpense += -base;
      }
    }
    final savingsRate = income > 0 ? (income - expense) / income : 0.0;
    final spendChange = prevExpense > 0 ? (expense - prevExpense) / prevExpense : null;
    final net = income - expense;
    final insightSaving = spendChange == null || spendChange <= 0;
    final insightTone = insightSaving ? MoneeColors.mintDeep : MoneeColors.amber;
    final insightWash = (insightSaving ? MoneeColors.mint : MoneeColors.amber).withValues(alpha: 0.13);
    final insightIcon = spendChange == null
        ? Icons.savings_rounded
        : spendChange == 0
            ? Icons.trending_flat_rounded
            : spendChange < 0
                ? Icons.trending_down_rounded
                : Icons.trending_up_rounded;
    final insightMessage = spendChange == null
        ? 'You kept ${(savingsRate * 100).round()}% of your income this month.'
        : spendChange == 0
            ? 'Spending is level with last month.'
            : spendChange < 0
                ? 'Spending is ${(spendChange.abs() * 100).round()}% lower than last month.'
                : 'Spending is ${(spendChange * 100).round()}% higher than last month.';

    // Daily expense trend for the last 14 days, drawn only when real data exists.
    final spark = List<double>.filled(14, 0);
    for (final tx in state.transactions) {
      if (!tx.isPaid || tx.type == TxType.transfer || tx.categoryId == kBalanceCategory || tx.amount >= 0) continue;
      final day = state.dateOnly(tx.date);
      final diff = state.dateOnly(now).difference(day).inDays;
      if (diff >= 0 && diff < 14) {
        final currency = state.accountById(tx.accountId)?.currency ?? settings.baseCurrency;
        spark[13 - diff] += state.toBase(-tx.amount, currency);
      }
    }
    final hasSpark = spark.any((v) => v > 0);

    final activeBudgets = state.budgets.where((b) => !b.archived).toList()
      ..sort((a, b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        return 0;
      });
    final goals = state.goals.where((g) => !g.archived).toList()
      ..sort((a, b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        return 0;
      });
    final unpaid = state.transactions.where((t) => !t.isPaid).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final recent = state.transactions.take(5).toList();
    final topCategories = categoryTotals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    final showBalance = settings.homeSections['balance'] ?? true;
    final showAccounts = settings.homeSections['accounts'] ?? true;
    final showFigures = settings.homeSections['figures'] ?? true;
    final showSafeToSpend = settings.homeSections['safeToSpend'] ?? true;
    final showBudgets = settings.homeSections['budgets'] ?? true;
    final showInsights = settings.homeSections['insights'] ?? true;
    final dueRecurring = state.dueRecurringCount;
    final showGoals = settings.homeSections['goals'] ?? true;
    final showUpcoming = settings.homeSections['upcoming'] ?? true;
    final showRecent = settings.homeSections['recent'] ?? true;
    final stripAccounts = state.homeStripAccounts;

    final rising = (spendChange ?? 0) > 0;
    final comparison = spendChange == null
        ? '${(savingsRate * 100).round()}% of income kept this month'
        : spendChange <= 0
            ? 'Spending ${(spendChange.abs() * 100).round()}% lower than last month'
            : 'Spending ${(spendChange * 100).round()}% higher than last month';
    final comparisonColor = spendChange == null || !rising
        ? const Color(0xFF7EE6CC)
        : const Color(0xFFE7B566);

    final headerWidget = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                state.formatMonthYear(now),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.texts.headlineMedium,
              ),
              const SizedBox(height: 4),
              Text(
                settings.name.trim().isEmpty ? 'Your money this month' : '${settings.name.trim()}\u2019s money this month',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.texts.bodySmall,
              ),
            ],
          ),
        ),
        if (settings.scanPayEnabled) ...[
          GlassIconButton(
            icon: Icons.qr_code_scanner_rounded,
            tooltip: 'Scan & pay',
            onTap: () => runScanPayFlow(context),
          ),
          const SizedBox(width: 8),
        ],
        GlassIconButton(
          icon: Icons.tune_rounded,
          tooltip: 'Customize Home',
          onTap: () => openHomeCustomization(context),
        ),
        const SizedBox(width: 8),
        GlassIconButton(
          icon: Icons.person_outline_rounded,
          tooltip: 'Settings',
          onTap: () => onOpenTab?.call(4),
        ),
      ],
    );

    final sections = <String, List<Widget>>{
      'balance': [
        if (showBalance)
          Container(
          decoration: BoxDecoration(
            color: MoneeColors.heroInk,
            borderRadius: BorderRadius.circular(Radii.xl),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Total balance',
                      style: TextStyle(
                        color: Color(0xB3F5F3EE),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0,
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: settings.hideAmounts ? 'Show amounts' : 'Hide amounts',
                    child: InkResponse(
                      onTap: () {
                        Haptics.tap();
                        state.updateSettings(settings.copyWith(hideAmounts: !settings.hideAmounts));
                      },
                      radius: 22,
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          settings.hideAmounts ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          size: 19,
                          color: const Color(0xB3F5F3EE),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: MoneyText(
                  state.homeTotalBalanceBase,
                  style: const TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 40,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -1.0,
                    color: MoneeColors.heroInkText,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    spendChange == null
                        ? Icons.savings_outlined
                        : rising
                            ? Icons.trending_up_rounded
                            : Icons.trending_down_rounded,
                    size: 16,
                    color: comparisonColor,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      comparison,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: comparisonColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    settings.baseCurrency,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              if (hasSpark) ...[
                const SizedBox(height: 20),
                Sparkline(
                  values: spark,
                  color: const Color(0xFF7EE6CC),
                  height: 52,
                  strokeWidth: 2,
                ),
              ],
              const SizedBox(height: 20),
              Container(height: 1, color: Colors.white.withValues(alpha: 0.10)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _HeroStat(
                      label: 'Income',
                      amount: income,
                      onTap: () {
                        Haptics.tap();
                        onOpenTab?.call(3);
                      },
                    ),
                  ),
                  Container(width: 1, height: 36, color: Colors.white.withValues(alpha: 0.10)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _HeroStat(
                      label: 'Expenses',
                      amount: expense,
                      onTap: () {
                        Haptics.tap();
                        onOpenTab?.call(3);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
      'accounts': [
        if (showAccounts && stripAccounts.isNotEmpty) _AccountBalanceStrip(accounts: stripAccounts),
      ],
      'figures': [
        if (showFigures)
          Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _FigureCard(
                label: 'Net this month',
                onTap: () {
                  Haptics.tap();
                  onOpenTab?.call(3);
                },
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: MoneyText(
                    income - expense,
                    compact: true,
                    signed: true,
                    style: context.texts.headlineSmall?.copyWith(
                      color: (income - expense) >= 0 ? context.colors.onSurface : MoneeColors.coral,
                    ),
                  ),
                ),
                caption: savingsRate >= 0
                    ? '${(savingsRate * 100).round()}% of income kept'
                    : 'More spent than earned',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _FigureCard(
                label: 'Accounts',
                onTap: () {
                  Haptics.tap();
                  Navigator.of(context).push(
                    RecedePageRoute<void>(stack: true, builder: (_) => const AccountsScreen()),
                  );
                },
                child: Text(
                  '${state.accounts.where((a) => !a.archived).length}',
                  maxLines: 1,
                  style: context.texts.headlineSmall,
                ),
                caption: 'Active accounts',
              ),
            ),
          ],
        ),
      ],
      'safeToSpend': [
        if (showSafeToSpend) const SafeToSpendCard(),
      ],
      'budgets': [
        if (showBudgets) ...[
          SectionHeader(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            title: 'Budgets',
            subtitle: activeBudgets.isEmpty
                ? 'Nothing tracked yet'
                : '${activeBudgets.length} active · ${state.formatMonthYear(now)}',
            actionLabel: activeBudgets.isEmpty ? null : 'See all',
            onAction: () => onOpenTab?.call(2),
          ),
          if (activeBudgets.isEmpty)
            GlassCard(
              onTap: () {
                Haptics.tap();
                onOpenTab?.call(2);
              },
              radius: Radii.lg,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: context.mutedSurface,
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                    child: Icon(Icons.donut_large_outlined, size: 20, color: context.colors.onSurfaceVariant),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Create your first budget', style: context.texts.titleSmall),
                        const SizedBox(height: 2),
                        Text('Set a monthly limit and track it by category.', style: context.texts.bodySmall),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: context.colors.onSurfaceVariant),
                ],
              ),
            )
          else
            SizedBox(
              height: 148,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: activeBudgets.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final budget = activeBudgets[index];
                  final spent = state.budgetSpent(budget, now);
                  final progress = budget.amount > 0 ? spent / budget.amount : 0.0;
                  final color = Color(budget.color);
                  final over = spent > budget.amount;
                  return SizedBox(
                    width: 248,
                    child: GlassCard(
                      radius: Radii.lg,
                      padding: const EdgeInsets.all(16),
                      onTap: () {
                        Haptics.tap();
                        Navigator.of(context).push(
                          RecedePageRoute<void>(builder: (_) => BudgetDetailScreen(budgetId: budget.id)),
                        );
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(Radii.sm),
                                ),
                                child: Icon(iconFor(budget.icon), size: 18, color: color),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  budget.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.texts.titleSmall,
                                ),
                              ),
                              Text(
                                '${(progress * 100).clamp(0, 999).round()}%',
                                style: context.texts.labelMedium?.copyWith(
                                  color: over ? MoneeColors.coral : context.colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          MoneeProgressBar(
                            value: progress,
                            color: over ? MoneeColors.coral : color,
                            height: 6,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: MoneyText(
                                    spent,
                                    compact: true,
                                    style: context.texts.labelMedium?.copyWith(color: context.colors.onSurface),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Text('of ${state.money(budget.amount)}', style: context.texts.bodySmall),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            over
                                ? '${state.money(spent - budget.amount)} over'
                                : '${state.money(budget.amount - spent)} left',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.texts.bodySmall?.copyWith(
                              fontSize: 11.5,
                              color: over ? MoneeColors.coral : context.colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ],
      'insights': [
        if (showInsights) ...[
          SectionHeader(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            title: 'Insights',
            subtitle: 'Income, spending and where it went',
            actionLabel: 'See all',
            onAction: () => onOpenTab?.call(3),
          ),
          GlassCard(
            radius: Radii.lg,
            padding: const EdgeInsets.all(20),
            onTap: () {
              Haptics.tap();
              onOpenTab?.call(3);
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _InsightStat(
                        label: 'Income',
                        icon: Icons.south_west_rounded,
                        color: MoneeColors.mintDeep,
                        child: MoneyText(income, compact: true, style: context.texts.titleLarge?.copyWith(fontFamily: 'Sora')),
                      ),
                    ),
                    Container(width: 1, height: 42, color: context.colors.outline.withValues(alpha: 0.3)),
                    Expanded(
                      child: _InsightStat(
                        label: 'Spending',
                        icon: Icons.north_east_rounded,
                        color: MoneeColors.coral,
                        child: MoneyText(expense, compact: true, style: context.texts.titleLarge?.copyWith(fontFamily: 'Sora')),
                      ),
                    ),
                    Container(width: 1, height: 42, color: context.colors.outline.withValues(alpha: 0.3)),
                    Expanded(
                      child: _InsightStat(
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
                if (spendChange != null || income > 0) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: insightWash,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(insightIcon, size: 18, color: insightTone),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            insightMessage,
                            style: context.texts.bodySmall?.copyWith(fontSize: 12, color: context.colors.onSurface),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Container(height: 1, color: context.hairline),
                const SizedBox(height: 14),
                if (topCategories.isEmpty)
                  Text('No spending this month yet', style: context.texts.bodyMedium)
                else ...[
                  Text(
                    'TOP CATEGORIES',
                    style: context.texts.labelSmall?.copyWith(letterSpacing: 0.6),
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < topCategories.length.clamp(0, 3).toInt(); i++) ...[
                    _TopCategoryRow(
                      categoryId: topCategories[i].key,
                      amount: topCategories[i].value,
                      max: topCategories.first.value,
                    ),
                    if (i != topCategories.length.clamp(0, 3).toInt() - 1) const SizedBox(height: 14),
                  ],
                ],
              ],
            ),
          ),
        ],
      ],
      'goals': [
        if (showGoals) ...[
          SectionHeader(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            title: 'Goals',
            subtitle: goals.isEmpty ? 'Nothing saved toward yet' : '${goals.length} in progress',
            actionLabel: 'See all',
            onAction: () {
              Haptics.tap();
              Navigator.of(context).push(RecedePageRoute<void>(builder: (_) => const GoalsScreen()));
            },
          ),
          if (goals.isEmpty)
            GlassCard(
              onTap: () {
                Haptics.tap();
                Navigator.of(context).push(RecedePageRoute<void>(builder: (_) => const GoalsScreen()));
              },
              radius: Radii.lg,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: context.mutedSurface,
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                    child: Icon(Icons.flag_outlined, size: 20, color: context.colors.onSurfaceVariant),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Set a savings goal', style: context.texts.titleSmall),
                        const SizedBox(height: 2),
                        Text('Track progress toward what matters.', style: context.texts.bodySmall),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: context.colors.onSurfaceVariant),
                ],
              ),
            )
          else
            SizedBox(
              height: 154,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: goals.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final goal = goals[index];
                  final saved = state.goalProgress(goal);
                  final progress = goal.target > 0 ? (saved / goal.target).clamp(0.0, 1.0).toDouble() : 0.0;
                  final color = Color(goal.color);
                  return SizedBox(
                    width: 156,
                    child: GlassCard(
                      radius: Radii.lg,
                      padding: const EdgeInsets.all(16),
                      onTap: () {
                        Haptics.tap();
                        Navigator.of(context).push(RecedePageRoute<void>(builder: (_) => const GoalsScreen()));
                      },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          MoneeRingProgress(
                            progress: progress,
                            size: 64,
                            strokeWidth: 6,
                            color: color,
                            trackColor: color.withValues(alpha: 0.14),
                            child: Icon(iconFor(goal.icon), size: 20, color: color),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            goal.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.texts.labelMedium?.copyWith(color: context.colors.onSurface),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '${(progress * 100).round()}% of ${state.money(goal.target)}',
                              maxLines: 1,
                              softWrap: false,
                              style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ],
      'upcoming': [
        if (showUpcoming && unpaid.isNotEmpty) ...[
          SectionHeader(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            title: 'Upcoming & unpaid',
            subtitle: '${unpaid.length} item${unpaid.length == 1 ? '' : 's'} waiting',
            actionLabel: dueRecurring > 0 ? 'Post $dueRecurring due' : 'Activity',
            onAction: () async {
              if (dueRecurring <= 0) {
                onOpenTab?.call(1);
                return;
              }
              final posted = await state.autoPostDueRecurring(force: true);
              if (!context.mounted) return;
              Haptics.success();
              showMoneeSnack(
                context,
                posted == 1 ? '1 recurring item posted' : '$posted recurring items posted',
              );
            },
          ),
          GlassCard(
            radius: Radii.lg,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < unpaid.length.clamp(0, 4).toInt(); i++) ...[
                  TransactionTile(
                    tx: unpaid[i],
                    showDate: true,
                    onTap: () {
                      Haptics.tap();
                      Navigator.of(context).push(
                        RecedePageRoute<void>(stack: true, builder: (_) => TransactionDetailScreen(txId: unpaid[i].id)),
                      );
                    },
                  ),
                  if (i != unpaid.length.clamp(0, 4).toInt() - 1)
                    Padding(
                      padding: const EdgeInsets.only(left: 68, right: 16),
                      child: Container(height: 1, color: context.hairline),
                    ),
                ],
              ],
            ),
          ),
        ],
      ],
      'recent': [
        if (showRecent) ...[
        SectionHeader(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          title: 'Recent activity',
          subtitle: recent.isEmpty ? 'Your latest transactions' : 'Your last ${recent.length}',
          actionLabel: recent.isEmpty ? null : 'See all',
          onAction: () => onOpenTab?.call(1),
        ),
        if (recent.isEmpty)
          GlassCard(
            radius: Radii.lg,
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(Icons.receipt_long_outlined, size: 26, color: context.colors.onSurfaceVariant),
                const SizedBox(height: 12),
                Text('No transactions yet', style: context.texts.titleSmall),
                const SizedBox(height: 4),
                Text('Tap the + button to add your first one.', style: context.texts.bodySmall, textAlign: TextAlign.center),
              ],
            ),
          )
        else
          GlassCard(
            radius: Radii.lg,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < recent.length; i++) ...[
                  TransactionTile(
                    tx: recent[i],
                    onTap: () {
                      Haptics.tap();
                      Navigator.of(context).push(
                        RecedePageRoute<void>(stack: true, builder: (_) => TransactionDetailScreen(txId: recent[i].id)),
                      );
                    },
                  ),
                  if (i != recent.length - 1)
                    Padding(
                      padding: const EdgeInsets.only(left: 68, right: 16),
                      child: Container(height: 1, color: context.hairline),
                    ),
                ],
              ],
            ),
          ),
        ],
      ],
    };

    final order = <String>[];
    for (final key in [...settings.homeSectionOrder, ...kHomeSectionKeys]) {
      if (kHomeSectionKeys.contains(key) && !order.contains(key)) order.add(key);
    }
    final children = <Widget>[
      headerWidget,
      const SizedBox(height: 20),
    ];
    var firstSection = true;
    for (final key in order) {
      final parts = sections[key];
      if (parts == null || parts.isEmpty) continue;
      children.add(
        Padding(
          padding: EdgeInsets.only(top: firstSection ? 0 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: parts,
          ),
        ),
      );
      firstSection = false;
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(20, context.topInset + 16, 20, kDockClearance + context.bottomInset + 28),
      children: children,
    );
  }
}

class _AccountBalanceStrip extends StatelessWidget {
  final List<Account> accounts;

  const _AccountBalanceStrip({required this.accounts});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: accounts.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final account = accounts[index];
          final color = Color(account.color);
          final balance = state.accountBalance(account.id);
          return SizedBox(
            width: 152,
            child: GlassCard(
              radius: 18,
              padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
              onTap: () {
                Haptics.tap();
                Navigator.of(context).push(
                  RecedePageRoute<void>(stack: true, builder: (_) => const AccountsScreen()),
                );
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(iconFor(account.icon), size: 15, color: color),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          account.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.texts.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: MoneyText(
                            balance,
                            currency: account.currency,
                            compact: true,
                            style: context.texts.titleMedium?.copyWith(
                              fontFamily: 'Sora',
                              fontWeight: FontWeight.w600,
                              fontSize: 17,
                              letterSpacing: -0.2,
                              color: balance < 0 ? MoneeColors.coral : context.colors.onSurface,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(
                          account.currency,
                          style: context.texts.labelSmall?.copyWith(
                            fontSize: 9.5,
                            letterSpacing: 0.4,
                            color: context.colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  final String label;
  final double amount;
  final VoidCallback? onTap;

  const _HeroStat({required this.label, required this.amount, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.58),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: MoneyText(
            amount,
            compact: true,
            style: const TextStyle(
              color: MoneeColors.heroInkText,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              fontFamily: 'Sora',
            ),
          ),
        ),
      ],
      ),
    );
  }
}

class _FigureCard extends StatelessWidget {
  final String label;
  final Widget child;
  final String caption;
  final VoidCallback? onTap;

  const _FigureCard({required this.label, required this.child, required this.caption, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: Radii.lg,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.texts.bodySmall),
          const SizedBox(height: 8),
          child,
          const SizedBox(height: 4),
          Text(caption, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.texts.bodySmall?.copyWith(fontSize: 11.5)),
        ],
      ),
    );
  }
}

class _InsightStat extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final Widget child;

  const _InsightStat({required this.label, required this.icon, required this.color, required this.child});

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

class _TopCategoryRow extends StatelessWidget {
  final String categoryId;
  final double amount;
  final double max;

  const _TopCategoryRow({required this.categoryId, required this.amount, required this.max});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final category = state.categoryById(categoryId);
    final color = Color(category?.color ?? 0xFF8A8F96);
    return Row(
      children: [
        CategoryAvatar(categoryId: categoryId, size: 36),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      category?.name ?? 'Other',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.titleSmall,
                    ),
                  ),
                  MoneyText(amount, style: context.texts.labelLarge, alignment: Alignment.centerRight),
                ],
              ),
              const SizedBox(height: 8),
              MoneeProgressBar(
                value: max > 0 ? amount / max : 0,
                color: color,
                height: 4,
                trackColor: context.hairline,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
