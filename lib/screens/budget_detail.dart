import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/currency.dart';
import '../data/models.dart';
import '../theme/ambient_background.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';
import '../widgets/recede_route.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/ui.dart';
import 'transaction_detail.dart';

const List<String> kBudgetIcons = [
  'essentials',
  'home',
  'restaurant',
  'shopping_cart',
  'directions_car',
  'shopping_bag',
  'bolt',
  'movie',
  'favorite',
  'flight',
  'savings',
  'gift',
  'repeat',
  'star',
  'shield',
  'coffee',
  'subscriptions',
  'receipt',
  'school',
  'pets',
];

String budgetPeriodLabel(AppState state, Budget budget, DateTime anchor) {
  final range = state.budgetRange(budget, anchor);
  switch (budget.period) {
    case BudgetPeriod.daily:
      return state.formatDate(range.start);
    case BudgetPeriod.weekly:
      final end = range.end.subtract(const Duration(days: 1));
      return '${state.formatDateShort(range.start)} – ${state.formatDateShort(end)}';
    case BudgetPeriod.monthly:
      return state.formatMonthYear(range.start);
    case BudgetPeriod.yearly:
      return '${range.start.year}';
    case BudgetPeriod.custom:
      final end = range.end.subtract(const Duration(days: 1));
      return '${state.formatDateShort(range.start)} – ${state.formatDateShort(end)}';
  }
}

Future<void> showBudgetEditor(BuildContext context, {Budget? budget}) {
  return showGlassSheet<void>(
    context,
    (_) => _BudgetEditorSheet(budget: budget),
  );
}

class BudgetDetailScreen extends StatefulWidget {
  final String budgetId;
  const BudgetDetailScreen({super.key, required this.budgetId});

  @override
  State<BudgetDetailScreen> createState() => _BudgetDetailScreenState();
}

class _BudgetDetailScreenState extends State<BudgetDetailScreen> {
  DateTime _anchor = DateTime.now();

  Future<void> _openActions(AppState state, Budget budget) async {
    await showGlassSheet<void>(context, (sheetContext) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: budget.name, subtitle: 'Budget actions'),
          SettingTile(
            icon: Icons.edit_rounded,
            title: 'Edit budget',
            onTap: () {
              Navigator.pop(sheetContext);
              showBudgetEditor(context, budget: budget);
            },
          ),
          SettingTile(
            icon: Icons.copy_all_rounded,
            title: 'Duplicate budget',
            onTap: () async {
              Navigator.pop(sheetContext);
              final copy = Budget(
                id: state.newId(),
                name: '${budget.name} copy',
                amount: budget.amount,
                period: budget.period,
                startDate: budget.startDate,
                endDate: budget.endDate,
                categoryIds: budget.categoryIds,
                categoryLimits: budget.categoryLimits,
                accountId: budget.accountId,
                color: budget.color,
                icon: budget.icon,
                pinned: false,
                archived: false,
                rollover: budget.rollover,
                createdAt: DateTime.now(),
              );
              await state.saveBudget(copy);
              if (!mounted) return;
              Haptics.success();
              showMoneeSnack(context, 'Budget duplicated');
            },
          ),
          SettingTile(
            icon: budget.archived ? Icons.unarchive_rounded : Icons.archive_rounded,
            title: budget.archived ? 'Restore budget' : 'Archive budget',
            subtitle: budget.archived ? 'Bring this budget back to your active list' : 'Hide it without deleting its history',
            onTap: () async {
              Navigator.pop(sheetContext);
              await state.saveBudget(budget.copyWith(archived: !budget.archived));
              if (!mounted) return;
              Haptics.tap();
              showMoneeSnack(context, budget.archived ? 'Budget restored' : 'Budget archived');
            },
          ),
          SettingTile(
            icon: Icons.delete_outline_rounded,
            title: 'Delete budget',
            destructive: true,
            onTap: () async {
              Navigator.pop(sheetContext);
              final ok = await showConfirmDialog(
                context,
                title: 'Delete budget?',
                message: 'Your transactions will not be deleted. Only "${budget.name}" and its limits will be removed.',
                confirmLabel: 'Delete',
                danger: true,
              );
              if (!ok || !mounted) return;
              final navigator = Navigator.of(context);
              final previous = navigator.context;
              await state.deleteBudget(budget.id);
              if (!mounted) return;
              navigator.pop();
              showMoneeSnack(previous, 'Budget deleted');
            },
          ),
        ],
      );
    });
  }

  Future<void> _editLimit(AppState state, Budget budget, {String? categoryId}) async {
    final controller = TextEditingController(
      text: categoryId != null && budget.categoryLimits[categoryId] != null
          ? _trimNumber(budget.categoryLimits[categoryId]!)
          : '',
    );
    String? selected = categoryId;
    final List<Category> available;
    if (categoryId != null) {
      final c = state.categoryById(categoryId);
      available = c != null ? [c] : [];
    } else if (budget.categoryIds.isNotEmpty) {
      available = budget.categoryIds
          .map((id) => state.categoryById(id))
          .whereType<Category>()
          .where((c) => !budget.categoryLimits.containsKey(c.id))
          .toList();
    } else {
      available = state.categories
          .where((c) => !c.isIncome && c.parentId == null && c.id != kTransferCategory && !budget.categoryLimits.containsKey(c.id))
          .toList();
    }

    await showGlassSheet<void>(context, (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          final targetId = categoryId ?? selected ?? (available.isNotEmpty ? available.first.id : null);
          final targetCategory = state.categoryById(targetId);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(
                title: categoryId == null ? 'Add category limit' : 'Category limit',
                subtitle: targetCategory == null ? 'Choose a category and a cap for this budget period.' : state.categoryName(targetId),
              ),
              if (categoryId == null)
                if (available.isEmpty)
                  Text('Every eligible category already has a limit.', style: context.texts.bodySmall)
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in available)
                        ChoicePill(
                          label: c.name,
                          icon: iconFor(c.icon),
                          color: Color(c.color),
                          selected: targetId == c.id,
                          onTap: () => setSheetState(() => selected = c.id),
                        ),
                    ],
                  ),
              const SizedBox(height: 16),
              MoneeTextField(
                controller: controller,
                label: 'Limit per period',
                hint: '0.00',
                icon: Icons.attach_money_rounded,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  if (categoryId != null) ...[
                    Expanded(
                      child: SoftButton(
                        label: 'Remove',
                        icon: Icons.delete_outline_rounded,
                        foreground: MoneeColors.coral,
                        onPressed: () async {
                          final next = Map<String, double>.from(budget.categoryLimits)..remove(categoryId);
                          await state.saveBudget(budget.copyWith(categoryLimits: next));
                          if (context.mounted) Navigator.pop(sheetContext);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: GradientButton(
                      label: 'Save limit',
                      icon: Icons.check_rounded,
                      onPressed: () async {
                        final value = double.tryParse(controller.text.replaceAll(',', '').trim());
                        if (targetId == null || value == null || value <= 0) {
                          Haptics.error();
                          showMoneeSnack(sheetContext, 'Choose a category and enter a limit above zero', error: true);
                          return;
                        }
                        final next = Map<String, double>.from(budget.categoryLimits);
                        next[targetId] = value;
                        await state.saveBudget(budget.copyWith(categoryLimits: next));
                        if (context.mounted) {
                          Navigator.pop(sheetContext);
                          Haptics.success();
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      );
    });
    controller.dispose();
  }

  String _trimNumber(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final budget = state.budgets.where((b) => b.id == widget.budgetId).firstOrNull;
    final currency = budget?.accountId != null ? state.accountById(budget!.accountId)?.currency : null;
    if (budget == null) {
      return AmbientScaffold(
        appBar: AppBar(
          leading: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Center(child: GlassIconButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop())),
          ),
          title: const Text('Budget'),
        ),
        body: const EmptyState(
          icon: Icons.donut_large_rounded,
          title: 'Budget not found',
          message: 'It may have been deleted.',
        ),
      );
    }

    final color = Color(budget.color);
    final range = state.budgetRange(budget, _anchor);
    final spent = state.budgetSpent(budget, _anchor);
    final effective = state.budgetEffectiveAmount(budget, _anchor);
    final progress = effective > 0 ? spent / effective : 0.0;
    final remaining = effective - spent;
    final over = remaining < 0;
    final nearLimit = !over && progress >= state.settings.budgetAlertThreshold;
    final transactions = state.budgetTransactions(budget, _anchor)..sort((a, b) => b.date.compareTo(a.date));
    final limitIds = budget.categoryIds.isNotEmpty
        ? budget.categoryIds
        : budget.categoryLimits.keys.toList();
    final state2 = state;

    return AmbientScaffold(
      appBar: AppBar(
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(child: GlassIconButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop())),
        ),
        title: Text(budget.archived ? 'Archived budget' : 'Budget', style: context.texts.titleLarge),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: GlassIconButton(icon: Icons.more_horiz_rounded, onTap: () => _openActions(state, budget)),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 40 + context.bottomInset),
        children: [
          // Period switcher
          Row(
            children: [
              GlassIconButton(
                icon: Icons.chevron_left_rounded,
                size: 40,
                onTap: () => setState(() => _anchor = state.shiftPeriod(budget, _anchor, -1)),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(budgetPeriodLabel(state, budget, _anchor), style: context.texts.titleSmall, textAlign: TextAlign.center),
                    Text(budget.period.label, style: context.texts.bodySmall, textAlign: TextAlign.center),
                  ],
                ),
              ),
              GlassIconButton(
                icon: Icons.chevron_right_rounded,
                size: 40,
                onTap: () => setState(() => _anchor = state.shiftPeriod(budget, _anchor, 1)),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Hero card
          GlassCard(
            radius: 28,
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(iconFor(budget.icon), color: color, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(budget.name, style: context.texts.headlineSmall),
                          const SizedBox(height: 3),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              TagBadge(label: budget.period.label, color: color, icon: Icons.repeat_rounded),
                              if (budget.rollover) const TagBadge(label: 'Rollover', color: MoneeColors.sky, icon: Icons.autorenew_rounded),
                              if (budget.accountId != null)
                                TagBadge(label: state.accountName(budget.accountId), color: MoneeColors.indigo, icon: Icons.account_balance_wallet_rounded),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                MoneeRingProgress(
                  progress: progress,
                  size: 176,
                  strokeWidth: 15,
                  color: over ? MoneeColors.coral : color,
                  gradient: LinearGradient(
                    colors: over ? const [MoneeColors.coral, Color(0xFFFF3D8B)] : [color, Color.lerp(color, MoneeColors.indigo, 0.55)!],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${(progress * 100).clamp(0, 999).round()}%',
                        style: context.texts.displaySmall?.copyWith(fontFamily: 'Sora', fontSize: 30),
                      ),
                      const SizedBox(height: 2),
                      Text('used', style: context.texts.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _StatBlock(
                        label: 'Spent',
                        child: MoneyText(
                          spent,
                          currency: currency,
                          style: context.texts.titleMedium?.copyWith(fontFamily: 'Sora'),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _StatBlock(
                        label: 'Limit',
                        child: MoneyText(
                          effective,
                          currency: currency,
                          style: context.texts.titleMedium?.copyWith(fontFamily: 'Sora'),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _StatBlock(
                        label: over ? 'Over by' : 'Remaining',
                        child: MoneyText(
                          remaining.abs(),
                          currency: currency,
                          style: context.texts.titleMedium?.copyWith(
                            fontFamily: 'Sora',
                            color: over ? MoneeColors.coral : MoneeColors.mintDeep,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (effective != budget.amount) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Includes ${state.money(effective - budget.amount, currency: currency)} rolled over from earlier periods.',
                    style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 16),
                MoneeProgressBar(
                  value: progress,
                  color: over ? MoneeColors.coral : color,
                  height: 10,
                  trackColor: color.withValues(alpha: context.isDark ? 0.14 : 0.12),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.calendar_today_rounded, size: 14, color: context.colors.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${state.formatDateShort(range.start)} – ${state.formatDateShort(range.end.subtract(const Duration(days: 1)))}',
                        style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                      ),
                    ),
                    if (budget.period != BudgetPeriod.custom)
                      Text(
                        '${state.money(remaining / _daysInRange(range, _anchor), currency: currency)}/day',
                        style: context.texts.bodySmall?.copyWith(fontSize: 11.5, fontWeight: FontWeight.w700, color: context.colors.onSurface),
                      ),
                  ],
                ),
                if (over || nearLimit) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: (over ? MoneeColors.coral : MoneeColors.amber).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: (over ? MoneeColors.coral : MoneeColors.amber).withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          over ? Icons.warning_amber_rounded : Icons.notifications_active_rounded,
                          size: 18,
                          color: over ? MoneeColors.coral : MoneeColors.amber,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            over
                                ? 'You are ${state.money(-remaining, currency: currency)} over this budget.'
                                : 'Heads up — you have used ${(progress * 100).round()}% of this budget.',
                            style: context.texts.bodySmall?.copyWith(color: context.colors.onSurface, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Category limits
          SectionHeader(
            title: 'Category limits',
            subtitle: 'Cap individual categories inside this budget',
            actionLabel: 'Add limit',
            onAction: () => _editLimit(state2, budget),
          ),
          if (limitIds.isEmpty)
            GlassCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.tune_rounded, color: context.colors.onSurfaceVariant, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No category limits yet. Add a cap to keep one category from eating the whole budget.',
                      style: context.texts.bodySmall,
                    ),
                  ),
                ],
              ),
            )
          else
            GlassCard(
              radius: 24,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  for (var i = 0; i < limitIds.length; i++)
                    Builder(
                      builder: (context) {
                        final id = limitIds[i];
                        final c = state.categoryById(id);
                        final limit = budget.categoryLimits[id];
                        final catSpent = state.budgetSpent(budget, _anchor, categoryId: id);
                        final ratio = limit != null && limit > 0 ? catSpent / limit : 0.0;
                        final catColor = Color(c?.color ?? 0xFF94A3B8);
                        final catOver = limit != null && catSpent > limit;
                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _editLimit(state2, budget, categoryId: id),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
                              child: Row(
                                children: [
                                  CategoryAvatar(categoryId: id, size: 38),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                c?.name ?? 'Category',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: context.texts.titleSmall,
                                              ),
                                            ),
                                            Text(
                                              limit == null
                                                  ? '${state.money(catSpent, currency: currency)} spent'
                                                  : '${state.money(catSpent, currency: currency)} / ${state.money(limit, currency: currency)}',
                                              style: context.texts.bodySmall?.copyWith(
                                                fontSize: 11.5,
                                                color: catOver ? MoneeColors.coral : context.colors.onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 7),
                                        if (limit != null)
                                          MoneeProgressBar(
                                            value: ratio,
                                            color: catOver ? MoneeColors.coral : catColor,
                                            height: 6,
                                          )
                                        else
                                          Text('No limit set · tap to add', style: context.texts.bodySmall?.copyWith(fontSize: 11)),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(Icons.edit_rounded, size: 15, color: context.colors.onSurfaceVariant),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),

          // Transactions
          SectionHeader(
            title: 'Transactions',
            subtitle: '${transactions.length} in this period',
          ),
          if (transactions.isEmpty)
            GlassCard(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Text('No spending matches this budget in the selected period.', style: context.texts.bodySmall, textAlign: TextAlign.center),
              ),
            )
          else
            GlassCard(
              radius: 24,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < transactions.length.clamp(0, 30).toInt(); i++) ...[
                    TransactionTile(
                      tx: transactions[i],
                      showDate: true,
                      onTap: () {
                        Haptics.tap();
                        Navigator.of(context).push(
                          RecedePageRoute<void>(builder: (_) => TransactionDetailScreen(txId: transactions[i].id)),
                        );
                      },
                    ),
                    if (i != transactions.length.clamp(0, 30).toInt() - 1)
                      Padding(
                        padding: const EdgeInsets.only(left: 68, right: 12),
                        child: Divider(color: context.colors.outline.withValues(alpha: 0.18)),
                      ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  double _daysInRange(DateTimeRange range, DateTime anchor) {
    final total = range.end.difference(range.start).inDays;
    if (total <= 0) return 1;
    // For the current period, spread the remaining amount over the days left.
    final today = DateTime(anchor.year, anchor.month, anchor.day);
    final start = DateTime(range.start.year, range.start.month, range.start.day);
    final end = DateTime(range.end.year, range.end.month, range.end.day);
    if (!today.isBefore(start) && today.isBefore(end)) {
      final left = end.difference(today).inDays;
      return left < 1 ? 1 : left.toDouble();
    }
    return total.toDouble();
  }
}

class _StatBlock extends StatelessWidget {
  final String label;
  final Widget child;
  const _StatBlock({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label.toUpperCase(), style: context.texts.labelSmall?.copyWith(fontSize: 10, letterSpacing: 0.8)),
        const SizedBox(height: 5),
        FittedBox(fit: BoxFit.scaleDown, child: child),
      ],
    );
  }
}

class _BudgetEditorSheet extends StatefulWidget {
  final Budget? budget;
  const _BudgetEditorSheet({this.budget});

  @override
  State<_BudgetEditorSheet> createState() => _BudgetEditorSheetState();
}

class _BudgetEditorSheetState extends State<_BudgetEditorSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;
  BudgetPeriod _period = BudgetPeriod.monthly;
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now().add(const Duration(days: 30));
  final Set<String> _categoryIds = {};
  String? _accountId;
  bool _rollover = false;
  bool _pinned = true;
  int _colorValue = 0xFF2EC4A0;
  String _icon = 'essentials';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final b = widget.budget;
    _nameController = TextEditingController(text: b?.name ?? '');
    _amountController = TextEditingController(
      text: b == null ? '' : (b.amount == b.amount.roundToDouble() ? b.amount.toStringAsFixed(0) : b.amount.toStringAsFixed(2)),
    );
    if (b != null) {
      _period = b.period;
      _startDate = b.startDate;
      _endDate = b.endDate ?? b.startDate.add(const Duration(days: 30));
      _categoryIds.addAll(b.categoryIds);
      _accountId = b.accountId;
      _rollover = b.rollover;
      _pinned = b.pinned;
      _colorValue = b.color;
      _icon = b.icon;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool start}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? _startDate : _endDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        _startDate = picked;
        if (_endDate.isBefore(picked)) _endDate = picked.add(const Duration(days: 30));
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final state = context.read<AppState>();
    final name = _nameController.text.trim();
    final amount = double.tryParse(_amountController.text.replaceAll(',', '').trim());
    if (name.isEmpty) {
      Haptics.error();
      showMoneeSnack(context, 'Give your budget a name', error: true);
      return;
    }
    if (amount == null || amount <= 0) {
      Haptics.error();
      showMoneeSnack(context, 'Enter a budget amount above zero', error: true);
      return;
    }
    if (_period == BudgetPeriod.custom && _endDate.isBefore(_startDate)) {
      Haptics.error();
      showMoneeSnack(context, 'The end date must be after the start date', error: true);
      return;
    }
    setState(() => _saving = true);
    final existing = widget.budget;
    final budget = Budget(
      id: existing?.id ?? state.newId(),
      name: name,
      amount: amount,
      period: _period,
      startDate: _startDate,
      endDate: _period == BudgetPeriod.custom ? _endDate : null,
      categoryIds: _categoryIds.toList(),
      categoryLimits: existing?.categoryLimits ?? const {},
      accountId: _accountId,
      color: _colorValue,
      icon: _icon,
      pinned: _pinned,
      archived: existing?.archived ?? false,
      rollover: _rollover,
      createdAt: existing?.createdAt ?? DateTime.now(),
    );
    await state.saveBudget(budget);
    if (!mounted) return;
    final navigator = Navigator.of(context);
    navigator.pop();
    Haptics.success();
    showMoneeSnack(navigator.context, existing == null ? 'Budget created' : 'Budget updated');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final editing = widget.budget != null;
    final categories = state.categories
        .where((c) => !c.isIncome && c.parentId == null && c.id != kTransferCategory)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: editing ? 'Edit budget' : 'New budget',
          subtitle: 'Set a limit, pick a period and choose what it tracks.',
        ),
        MoneeTextField(
          controller: _nameController,
          label: 'Budget name',
          hint: 'e.g. Monthly Essentials',
          icon: Icons.donut_large_rounded,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 12),
        MoneeTextField(
          controller: _amountController,
          label: 'Limit amount',
          hint: '0.00',
          icon: Icons.attach_money_rounded,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        const FormSectionLabel('Period'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in BudgetPeriod.values)
              ChoicePill(
                label: p == BudgetPeriod.custom ? 'Custom' : p.label,
                selected: _period == p,
                onTap: () => setState(() => _period = p),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _SheetTapField(
                icon: Icons.event_rounded,
                label: 'Starts ${state.formatDateShort(_startDate)}',
                onTap: () => _pickDate(start: true),
              ),
            ),
            if (_period == BudgetPeriod.custom) ...[
              const SizedBox(width: 10),
              Expanded(
                child: _SheetTapField(
                  icon: Icons.event_available_rounded,
                  label: 'Ends ${state.formatDateShort(_endDate)}',
                  onTap: () => _pickDate(start: false),
                ),
              ),
            ],
          ],
        ),
        const FormSectionLabel('Categories (leave empty to track all)'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in categories)
              ChoicePill(
                label: c.name,
                icon: iconFor(c.icon),
                color: Color(c.color),
                selected: _categoryIds.contains(c.id),
                onTap: () {
                  setState(() {
                    if (_categoryIds.contains(c.id)) {
                      _categoryIds.remove(c.id);
                    } else {
                      _categoryIds.add(c.id);
                    }
                  });
                },
              ),
          ],
        ),
        const FormSectionLabel('Account (optional)'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoicePill(
              label: 'All accounts',
              icon: Icons.all_inclusive_rounded,
              selected: _accountId == null,
              onTap: () => setState(() => _accountId = null),
            ),
            for (final a in state.accounts.where((a) => !a.archived))
              ChoicePill(
                label: a.name,
                icon: iconFor(a.icon),
                color: Color(a.color),
                selected: _accountId == a.id,
                onTap: () => setState(() => _accountId = a.id),
              ),
          ],
        ),
        const FormSectionLabel('Colour'),
        ColorPickerRow(
          selectedValue: _colorValue,
          onSelected: (value) => setState(() => _colorValue = value),
        ),
        const FormSectionLabel('Icon'),
        IconPickerGrid(
          selected: _icon,
          icons: kBudgetIcons,
          color: Color(_colorValue),
          onSelected: (value) => setState(() => _icon = value),
        ),
        const SizedBox(height: 8),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text('Roll over unused money', style: context.texts.titleSmall),
          subtitle: Text('Add what you did not spend last period to this one', style: context.texts.bodySmall),
          value: _rollover,
          onChanged: (value) {
            Haptics.tap();
            setState(() => _rollover = value);
          },
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text('Pin to top', style: context.texts.titleSmall),
          subtitle: Text('Keep this budget at the front of your list', style: context.texts.bodySmall),
          value: _pinned,
          onChanged: (value) {
            Haptics.tap();
            setState(() => _pinned = value);
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: SoftButton(
                label: 'Cancel',
                onPressed: () => Navigator.pop(context),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: GradientButton(
                label: editing ? 'Save budget' : 'Create budget',
                icon: Icons.check_rounded,
                loading: _saving,
                onPressed: _save,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _SheetTapField extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SheetTapField({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          Haptics.tap();
          onTap();
        },
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: context.isDark ? Colors.white.withValues(alpha: 0.055) : Colors.white.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.colors.outline.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 17, color: context.colors.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.texts.labelMedium?.copyWith(color: context.colors.onSurface, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
