import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';
import '../widgets/recede_route.dart';
import '../widgets/ui.dart';
import 'budget_detail.dart';

class BudgetsTab extends StatefulWidget {
  const BudgetsTab({super.key});

  @override
  State<BudgetsTab> createState() => _BudgetsTabState();
}

class _BudgetsTabState extends State<BudgetsTab> {
  bool _showArchived = false;
  late DateTime _anchor;

  @override
  void initState() {
    super.initState();
    _anchor = DateTime.now();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final active = state.budgets.where((b) => !b.archived).toList()
      ..sort((a, b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        return b.createdAt.compareTo(a.createdAt);
      });
    final archived = state.budgets.where((b) => b.archived).toList();

    // Combined snapshot across active budgets anchored to now.
    final now = DateTime.now();
    var totalLimit = 0.0;
    var totalSpent = 0.0;
    var overCount = 0;
    for (final b in active) {
      final spent = state.budgetSpent(b, now);
      final limit = state.budgetEffectiveAmount(b, now);
      totalLimit += limit;
      totalSpent += spent;
      if (spent > limit) overCount++;
    }
    final overall = totalLimit > 0 ? totalSpent / totalLimit : 0.0;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, context.topInset + 10, 20, 0),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Budgets', style: context.texts.displaySmall),
                      const SizedBox(height: 2),
                      Text(
                        active.isEmpty
                            ? 'Give every dollar a job'
                            : '${active.length} active${overCount > 0 ? ' · $overCount over limit' : ''}',
                        style: context.texts.bodySmall,
                      ),
                    ],
                  ),
                ),
                GlassIconButton(
                  icon: Icons.add_rounded,
                  tooltip: 'New budget',
                  onTap: () => _openEditor(context),
                ),
              ],
            ),
          ),
        ),
        if (active.isEmpty && archived.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.only(bottom: kDockClearance + 24 + context.bottomInset),
              child: EmptyState(
                icon: Icons.donut_large_rounded,
                title: 'No budgets yet',
                message: 'Set a weekly, monthly or custom limit and Monee will track every expense against it in real time.',
                actionLabel: 'Create a budget',
                onAction: () => _openEditor(context),
              ),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, kDockClearance + 28 + context.bottomInset),
            sliver: SliverList.list(
              children: [
                if (active.isNotEmpty) ...[
                  // Overview card
                  GlassCard(
                    radius: 28,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: MoneeColors.mint.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(Icons.pie_chart_rounded, color: MoneeColors.mintDeep, size: 22),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('All budgets', style: context.texts.titleSmall),
                                  Text('Combined position this period', style: context.texts.bodySmall?.copyWith(fontSize: 11.5)),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: (overall > 1 ? MoneeColors.coral : MoneeColors.mintDeep).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(Radii.pill),
                              ),
                              child: Text(
                                '${(overall * 100).clamp(0, 999).round()}%',
                                style: context.texts.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: overall > 1 ? MoneeColors.coral : MoneeColors.mintDeep,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        MoneeProgressBar(
                          value: overall,
                          color: overall > 1 ? MoneeColors.coral : MoneeColors.mintDeep,
                          height: 10,
                          trackColor: MoneeColors.mint.withValues(alpha: context.isDark ? 0.14 : 0.12),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _OverviewStat(
                                label: 'Spent',
                                child: MoneyText(spent0(totalSpent), style: context.texts.titleMedium?.copyWith(fontFamily: 'Sora')),
                              ),
                            ),
                            Expanded(
                              child: _OverviewStat(
                                label: 'Limit',
                                child: MoneyText(totalLimit, style: context.texts.titleMedium?.copyWith(fontFamily: 'Sora')),
                              ),
                            ),
                            Expanded(
                              child: _OverviewStat(
                                label: totalSpent > totalLimit ? 'Over by' : 'Available',
                                child: MoneyText(
                                  (totalLimit - totalSpent).abs(),
                                  style: context.texts.titleMedium?.copyWith(
                                    fontFamily: 'Sora',
                                    color: totalSpent > totalLimit ? MoneeColors.coral : MoneeColors.mintDeep,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  const SizedBox(height: 8),
                ],
                for (final budget in active) ...[
                  _BudgetCard(
                    budget: budget,
                    onTap: () {
                      Haptics.tap();
                      Navigator.of(context).push(
                        RecedePageRoute<void>(builder: (_) => BudgetDetailScreen(budgetId: budget.id)),
                      );
                    },
                    onEdit: () => showBudgetEditor(context, budget: budget),
                  ),
                  const SizedBox(height: 14),
                ],
                if (archived.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  GlassCard(
                    radius: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    onTap: () {
                      Haptics.tap();
                      setState(() => _showArchived = !_showArchived);
                    },
                    child: Row(
                      children: [
                        Icon(Icons.archive_rounded, size: 19, color: context.colors.onSurfaceVariant),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Archived budgets (${archived.length})',
                            style: context.texts.titleSmall,
                          ),
                        ),
                        AnimatedRotation(
                          turns: _showArchived ? 0.5 : 0,
                          duration: const Duration(milliseconds: 220),
                          child: Icon(Icons.expand_more_rounded, color: context.colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  AnimatedCrossFade(
                    duration: const Duration(milliseconds: 260),
                    crossFadeState: _showArchived ? CrossFadeState.showFirst : CrossFadeState.showSecond,
                    firstChild: Column(
                      children: [
                        const SizedBox(height: 14),
                        for (final budget in archived) ...[
                          _BudgetCard(
                            budget: budget,
                            onTap: () {
                              Haptics.tap();
                              Navigator.of(context).push(
                                RecedePageRoute<void>(builder: (_) => BudgetDetailScreen(budgetId: budget.id)),
                              );
                            },
                            onEdit: () => showBudgetEditor(context, budget: budget),
                          ),
                          const SizedBox(height: 14),
                        ],
                      ],
                    ),
                    secondChild: const SizedBox(width: double.infinity),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  double spent0(double value) => value;

  Future<void> _openEditor(BuildContext context) async {
    Haptics.tap();
    await showBudgetEditor(context);
  }
}

class _OverviewStat extends StatelessWidget {
  final String label;
  final Widget child;
  const _OverviewStat({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.texts.labelSmall?.copyWith(fontSize: 11)),
        const SizedBox(height: 4),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: child),
      ],
    );
  }
}

class _BudgetCard extends StatelessWidget {
  final Budget budget;
  final VoidCallback onTap;
  final VoidCallback onEdit;

  const _BudgetCard({required this.budget, required this.onTap, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final now = DateTime.now();
    final spent = state.budgetSpent(budget, now);
    final limit = state.budgetEffectiveAmount(budget, now);
    final progress = limit > 0 ? spent / limit : 0.0;
    final remaining = limit - spent;
    final over = remaining < 0;
    final near = !over && progress >= state.settings.budgetAlertThreshold;
    final color = Color(budget.color);
    final label = budgetPeriodLabel(state, budget, now);
    final range = state.budgetRange(budget, now);
    final categoryNames = budget.categoryIds
        .map((id) => state.categoryById(id)?.name)
        .whereType<String>()
        .toList();

    return GlassCard(
      radius: 26,
      padding: const EdgeInsets.all(18),
      onTap: onTap,
      onLongPress: onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(iconFor(budget.icon), color: color, size: 23),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            budget.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.texts.titleMedium,
                          ),
                        ),
                        if (budget.pinned) ...[
                          const SizedBox(width: 6),
                          Icon(Icons.push_pin_rounded, size: 14, color: color),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$label · ${budget.period.label}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${(progress * 100).clamp(0, 999).round()}%',
                    style: context.texts.titleMedium?.copyWith(
                      fontFamily: 'Sora',
                      color: over ? MoneeColors.coral : color,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Icon(Icons.chevron_right_rounded, size: 18, color: context.colors.onSurfaceVariant),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          MoneeProgressBar(
            value: progress,
            height: 9,
            color: over ? MoneeColors.coral : (near ? MoneeColors.amber : color),
            trackColor: color.withValues(alpha: context.isDark ? 0.14 : 0.11),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: context.texts.bodySmall?.copyWith(fontSize: 12.5),
                    children: [
                      TextSpan(
                        text: state.money(spent),
                        style: context.texts.titleSmall?.copyWith(fontFamily: 'Sora', fontWeight: FontWeight.w800),
                      ),
                      TextSpan(text: ' of ${state.money(limit)}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: (over ? MoneeColors.coral : (near ? MoneeColors.amber : MoneeColors.mintDeep)).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(Radii.pill),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      over
                          ? '${state.money(-remaining)} over'
                          : '${state.money(remaining)} left',
                      maxLines: 1,
                      softWrap: false,
                      style: context.texts.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: over ? MoneeColors.coral : (near ? MoneeColors.amber : MoneeColors.mintDeep),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (categoryNames.isNotEmpty || budget.rollover) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (budget.rollover)
                  const TagBadge(label: 'Rollover', color: MoneeColors.sky, icon: Icons.autorenew_rounded),
                for (final name in categoryNames.take(4)) TagBadge(label: name, color: color),
                if (categoryNames.length > 4) TagBadge(label: '+${categoryNames.length - 4} more', color: color),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.calendar_today_rounded, size: 12, color: context.colors.onSurfaceVariant),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  '${state.formatDateShort(range.start)} – ${state.formatDateShort(range.end.subtract(const Duration(days: 1)))}',
                  style: context.texts.bodySmall?.copyWith(fontSize: 11),
                ),
              ),
              Text('Tap to open', style: context.texts.bodySmall?.copyWith(fontSize: 11, fontWeight: FontWeight.w700)),
              const SizedBox(width: 2),
              Icon(Icons.arrow_forward_rounded, size: 12, color: context.colors.onSurfaceVariant),
            ],
          ),
        ],
      ),
    );
  }
}
