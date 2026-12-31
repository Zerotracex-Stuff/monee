import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';
import '../widgets/recede_route.dart';
import '../widgets/rolling_number.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/ui.dart';
import 'budget_detail.dart';
import 'goals_screen.dart';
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
      if (!tx.isPaid || tx.type == TxType.transfer) continue;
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

    // Daily expense trend for the last 14 days in the hero card.
    final spark = List<double>.filled(14, 0);
    for (final tx in state.transactions) {
      if (!tx.isPaid || tx.type == TxType.transfer || tx.amount >= 0) continue;
      final day = state.dateOnly(tx.date);
      final diff = state.dateOnly(now).difference(day).inDays;
      if (diff >= 0 && diff < 14) {
        final currency = state.accountById(tx.accountId)?.currency ?? settings.baseCurrency;
        spark[13 - diff] += state.toBase(-tx.amount, currency);
      }
    }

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

    final showBudgets = settings.homeSections['budgets'] ?? true;
    final showInsights = settings.homeSections['insights'] ?? true;
    final showGoals = settings.homeSections['goals'] ?? true;
    final showUpcoming = settings.homeSections['upcoming'] ?? true;

    return ListView(
      padding: EdgeInsets.fromLTRB(20, context.topInset + 12, 20, kDockClearance + context.bottomInset + 28),
      children: [
        // Greeting header
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_greeting(now), style: context.texts.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
                  const SizedBox(height: 2),
                  Text(
                    settings.name.trim().isEmpty ? 'Welcome to Monee' : 'Hey, ${settings.name.trim()}',
                    style: context.texts.headlineMedium,
                  ),
                ],
              ),
            ),
            GlassIconButton(
              icon: Icons.auto_awesome_rounded,
              iconColor: Color(settings.accent),
              tooltip: 'Insights',
              onTap: () => onOpenTab?.call(3),
            ),
            const SizedBox(width: 10),
            GlassIconButton(
              icon: Icons.person_rounded,
              tooltip: 'Settings',
              onTap: () => onOpenTab?.call(4),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Hero balance card
        GlassCard(
          radius: 30,
          padding: EdgeInsets.zero,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0D3038), Color(0xFF132348), Color(0xFF24184A)],
          ),
          borderColor: Colors.white.withValues(alpha: 0.16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0E2740).withValues(alpha: 0.45),
              blurRadius: 34,
              offset: const Offset(0, 16),
            ),
          ],
          child: Stack(
            children: [
              Positioned(
                top: -70,
                right: -50,
                child: Container(
                  width: 210,
                  height: 210,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [Color(settings.accent).withValues(alpha: 0.50), Color(settings.accent).withValues(alpha: 0.0)],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: -80,
                left: -30,
                child: Container(
                  width: 190,
                  height: 190,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [MoneeColors.indigo.withValues(alpha: 0.42), MoneeColors.indigo.withValues(alpha: 0.0)],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(Radii.pill),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                          ),
                          child: const Text(
                            'TOTAL BALANCE',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: () {
                            Haptics.tap();
                            state.updateSettings(settings.copyWith(hideAmounts: !settings.hideAmounts));
                          },
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.10),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              settings.hideAmounts ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                              size: 18,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: MoneyText(
                        state.totalBalanceBase,
                        style: const TextStyle(
                          fontFamily: 'Sora',
                          fontSize: 38,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.8,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          (spendChange ?? 0) <= 0 ? Icons.trending_down_rounded : Icons.trending_up_rounded,
                          size: 15,
                          color: (spendChange ?? 0) <= 0 ? MoneeColors.mint : MoneeColors.amber,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            spendChange == null
                                ? '${(savingsRate * 100).round()}% savings rate this month'
                                : spendChange <= 0
                                    ? 'Spending ${(spendChange.abs() * 100).round()}% lower than last month'
                                    : 'Spending ${(spendChange * 100).round()}% higher than last month',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: (spendChange ?? 0) <= 0 ? MoneeColors.mint : MoneeColors.amber,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          settings.baseCurrency,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Sparkline(
                      values: spark.any((v) => v > 0) ? spark : const [4, 8, 6, 12, 9, 16, 13, 20, 15, 22, 18, 25, 21, 27],
                      color: Colors.white.withValues(alpha: 0.9),
                      height: 50,
                      strokeWidth: 2.2,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _HeroStat(
                            icon: Icons.arrow_downward_rounded,
                            label: 'Income',
                            color: MoneeColors.mint,
                            amount: income,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _HeroStat(
                            icon: Icons.arrow_upward_rounded,
                            label: 'Expenses',
                            color: MoneeColors.pink,
                            amount: expense,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Quick snapshot strip
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _MiniMetric(
                icon: Icons.savings_rounded,
                label: 'Net this month',
                value: income - expense,
                signed: true,
                color: (income - expense) >= 0 ? MoneeColors.mint : MoneeColors.coral,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MiniMetric(
                icon: Icons.account_balance_wallet_rounded,
                label: 'Accounts',
                value: null,
                text: '${state.accounts.where((a) => !a.archived).length} active',
                color: MoneeColors.sky,
              ),
            ),
          ],
        ),

        // Budgets preview
        if (showBudgets) ...[
          SectionHeader(
            title: 'Budgets',
            subtitle: activeBudgets.isEmpty ? 'Keep spending on track' : '${activeBudgets.length} active · ${state.formatMonthYear(now)}',
            actionLabel: activeBudgets.isEmpty ? null : 'See all',
            onAction: () => onOpenTab?.call(2),
          ),
          if (activeBudgets.isEmpty)
            GlassCard(
              onTap: () {
                Haptics.tap();
                onOpenTab?.call(2);
              },
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: MoneeColors.mint.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(Icons.donut_large_rounded, color: MoneeColors.mintDeep),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Create your first budget', style: context.texts.titleSmall),
                        const SizedBox(height: 2),
                        Text('Set a monthly limit and track category limits in real time.', style: context.texts.bodySmall),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: context.colors.onSurfaceVariant),
                ],
              ),
            )
          else
            SizedBox(
              height: 150,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: activeBudgets.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final budget = activeBudgets[index];
                  final spent = state.budgetSpent(budget, now);
                  final progress = budget.amount > 0 ? spent / budget.amount : 0.0;
                  final color = Color(budget.color);
                  final over = spent > budget.amount;
                  return SizedBox(
                    width: 250,
                    child: GlassCard(
                      radius: 24,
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
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(iconFor(budget.icon), size: 19, color: color),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(budget.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.texts.titleSmall),
                              ),
                              Text(
                                '${(progress * 100).clamp(0, 999).round()}%',
                                style: context.texts.labelMedium?.copyWith(color: over ? MoneeColors.coral : color, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                          const Spacer(),
                          MoneeProgressBar(
                            value: progress,
                            color: over ? MoneeColors.coral : color,
                            height: 8,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: MoneyText(
                                  spent,
                                  compact: true,
                                  style: context.texts.labelMedium?.copyWith(color: context.colors.onSurface, fontWeight: FontWeight.w800),
                                ),
                              ),
                              Text('of ${state.compactMoney(budget.amount)}', style: context.texts.bodySmall?.copyWith(fontSize: 11.5)),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            over ? '${state.money(spent - budget.amount)} over' : '${state.money(budget.amount - spent)} left',
                            style: context.texts.bodySmall?.copyWith(fontSize: 11, color: over ? MoneeColors.coral : context.colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],

        // Insights / top spending
        if (showInsights) ...[
          SectionHeader(
            title: 'Where money went',
            subtitle: 'Top categories this month',
            actionLabel: 'Insights',
            onAction: () => onOpenTab?.call(3),
          ),
          GlassCard(
            radius: 24,
            padding: const EdgeInsets.all(18),
            child: topCategories.isEmpty
                ? Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded, color: context.colors.onSurfaceVariant, size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Text('No spending this month yet. Your top categories will appear here.', style: context.texts.bodySmall)),
                    ],
                  )
                : Column(
                    children: [
                      for (var i = 0; i < topCategories.length.clamp(0, 3).toInt(); i++) ...[
                        _TopCategoryRow(
                          categoryId: topCategories[i].key,
                          amount: topCategories[i].value,
                          max: topCategories.first.value,
                        ),
                        if (i != topCategories.length.clamp(0, 3).toInt() - 1) const SizedBox(height: 14),
                      ],
                      if (savingsRate != 0) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: MoneeColors.amber.withValues(alpha: context.isDark ? 0.12 : 0.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: MoneeColors.amber.withValues(alpha: 0.25)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.lightbulb_rounded, size: 17, color: MoneeColors.amber),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  savingsRate >= 0.2
                                      ? 'Nice — you kept ${(savingsRate * 100).round()}% of your income this month.'
                                      : savingsRate >= 0
                                          ? 'You kept ${(savingsRate * 100).round()}% of income. Aim for 20% to boost savings.'
                                          : 'You spent more than you earned this month. Check your top categories.',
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
        ],

        // Goals preview
        if (showGoals) ...[
          SectionHeader(
            title: 'Goals',
            subtitle: goals.isEmpty ? 'Save, lend and repay with purpose' : '${goals.length} in progress',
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
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: MoneeColors.indigo.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(Icons.flag_rounded, color: MoneeColors.indigo),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Set a savings goal', style: context.texts.titleSmall),
                        const SizedBox(height: 2),
                        Text('Track progress toward the things that matter.', style: context.texts.bodySmall),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: context.colors.onSurfaceVariant),
                ],
              ),
            )
          else
            SizedBox(
              height: 142,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: goals.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final goal = goals[index];
                  final saved = state.goalProgress(goal);
                  final progress = goal.target > 0 ? (saved / goal.target).clamp(0.0, 1.0).toDouble() : 0.0;
                  final color = Color(goal.color);
                  return SizedBox(
                    width: 160,
                    child: GlassCard(
                      radius: 24,
                      padding: const EdgeInsets.all(14),
                      onTap: () {
                        Haptics.tap();
                        Navigator.of(context).push(RecedePageRoute<void>(builder: (_) => const GoalsScreen()));
                      },
                      child: Column(
                        children: [
                          MoneeRingProgress(
                            progress: progress,
                            size: 76,
                            strokeWidth: 7,
                            color: color,
                            gradient: LinearGradient(colors: [color, Color.lerp(color, MoneeColors.indigo, 0.55)!]),
                            child: Icon(iconFor(goal.icon), size: 22, color: color),
                          ),
                          const SizedBox(height: 8),
                          Text(goal.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.texts.labelMedium?.copyWith(color: context.colors.onSurface, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text('${(progress * 100).round()}% of ${state.compactMoney(goal.target)}', style: context.texts.bodySmall?.copyWith(fontSize: 11)),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],

        // Upcoming & unpaid
        if (showUpcoming && unpaid.isNotEmpty) ...[
          SectionHeader(
            title: 'Upcoming & unpaid',
            subtitle: '${unpaid.length} item${unpaid.length == 1 ? '' : 's'} waiting',
            actionLabel: 'Activity',
            onAction: () => onOpenTab?.call(1),
          ),
          GlassCard(
            radius: 24,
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
                        RecedePageRoute<void>(builder: (_) => TransactionDetailScreen(txId: unpaid[i].id)),
                      );
                    },
                  ),
                  if (i != unpaid.length.clamp(0, 4).toInt() - 1)
                    Padding(
                      padding: const EdgeInsets.only(left: 68, right: 12),
                      child: Divider(color: context.colors.outline.withValues(alpha: 0.18)),
                    ),
                ],
              ],
            ),
          ),
        ],

        // Recent activity
        SectionHeader(
          title: 'Recent activity',
          subtitle: recent.isEmpty ? 'Your latest transactions' : 'Your last ${recent.length}',
          actionLabel: recent.isEmpty ? null : 'See all',
          onAction: () => onOpenTab?.call(1),
        ),
        if (recent.isEmpty)
          GlassCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                Icon(Icons.receipt_long_rounded, size: 32, color: context.colors.onSurfaceVariant),
                const SizedBox(height: 10),
                Text('No transactions yet', style: context.texts.titleSmall),
                const SizedBox(height: 4),
                Text('Tap the + button to add your first one.', style: context.texts.bodySmall, textAlign: TextAlign.center),
              ],
            ),
          )
        else
          GlassCard(
            radius: 24,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < recent.length; i++) ...[
                  TransactionTile(
                    tx: recent[i],
                    onTap: () {
                      Haptics.tap();
                      Navigator.of(context).push(
                        RecedePageRoute<void>(builder: (_) => TransactionDetailScreen(txId: recent[i].id)),
                      );
                    },
                  ),
                  if (i != recent.length - 1)
                    Padding(
                      padding: const EdgeInsets.only(left: 68, right: 12),
                      child: Divider(color: context.colors.outline.withValues(alpha: 0.18)),
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  String _greeting(DateTime now) {
    if (now.hour < 12) return 'Good morning';
    if (now.hour < 17) return 'Good afternoon';
    return 'Good evening';
  }
}

class _HeroStat extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final double amount;

  const _HeroStat({required this.icon, required this.label, required this.color, required this.amount});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.62), fontSize: 11, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                MoneyText(
                  amount,
                  compact: true,
                  style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800, fontFamily: 'Sora'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  final IconData icon;
  final String label;
  final double? value;
  final String? text;
  final bool signed;
  final Color color;

  const _MiniMetric({
    required this.icon,
    required this.label,
    this.value,
    this.text,
    this.signed = false,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.texts.bodySmall?.copyWith(fontSize: 11)),
                const SizedBox(height: 2),
                if (value != null)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: MoneyText(
                      value!,
                      compact: true,
                      signed: signed,
                      style: context.texts.titleSmall?.copyWith(fontFamily: 'Sora', color: color, fontWeight: FontWeight.w700),
                    ),
                  )
                else
                  Text(text ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.texts.titleSmall?.copyWith(fontFamily: 'Sora', color: color)),
              ],
            ),
          ),
        ],
      ),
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
    final color = Color(category?.color ?? 0xFF94A3B8);
    return Row(
      children: [
        CategoryAvatar(categoryId: categoryId, size: 38),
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
              const SizedBox(height: 6),
              MoneeProgressBar(
                value: max > 0 ? amount / max : 0,
                color: color,
                height: 6,
                trackColor: color.withValues(alpha: context.isDark ? 0.12 : 0.10),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
