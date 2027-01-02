import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../theme/ambient_background.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';
import '../widgets/recede_route.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/ui.dart';
import 'transaction_detail.dart';

const List<String> kGoalIcons = [
  'flag',
  'savings',
  'flight',
  'home',
  'directions_car',
  'school',
  'favorite',
  'gift',
  'laptop',
  'phone',
  'beach',
  'shield',
  'diamond',
  'star',
  'payments',
  'handshake',
  'business',
  'pets',
];

class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  Future<void> _openEditor(BuildContext context, {Goal? goal}) async {
    Haptics.tap();
    await showGlassSheet<void>(context, (_) => _GoalEditorSheet(goal: goal));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final active = state.goals.where((g) => !g.archived).toList()
      ..sort((a, b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        return a.createdAt.compareTo(b.createdAt);
      });
    final archived = state.goals.where((g) => g.archived).toList();

    var totalTarget = 0.0;
    var totalSaved = 0.0;
    for (final g in active) {
      totalTarget += g.target;
      totalSaved += state.goalProgress(g);
    }

    return AmbientScaffold(
      appBar: AppBar(
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(child: GlassIconButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop())),
        ),
        title: Text('Goals', style: context.texts.titleLarge),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: GlassIconButton(icon: Icons.add_rounded, tooltip: 'New goal', onTap: () => _openEditor(context)),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 40 + context.bottomInset),
        children: [
          if (active.isNotEmpty) ...[
            GlassCard(
              radius: 28,
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  MoneeRingProgress(
                    progress: totalTarget > 0 ? totalSaved / totalTarget : 0,
                    size: 104,
                    strokeWidth: 10,
                    color: context.colors.primary,
                    gradient: LinearGradient(
                      colors: [
                        context.colors.primary,
                        Color.lerp(context.colors.primary, MoneeColors.indigo, 0.6)!,
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${totalTarget > 0 ? (totalSaved / totalTarget * 100).clamp(0, 999).round() : 0}%',
                          style: context.texts.titleLarge?.copyWith(fontFamily: 'Sora'),
                        ),
                        Text('funded', style: context.texts.bodySmall?.copyWith(fontSize: 10)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Your goals', style: context.texts.titleMedium),
                        const SizedBox(height: 6),
                        Text(
                          '${state.money(totalSaved)} put aside across ${active.length} goal${active.length == 1 ? '' : 's'}.',
                          style: context.texts.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            TagBadge(label: '${state.money(totalTarget)} target', color: MoneeColors.indigo, icon: Icons.flag_rounded),
                            TagBadge(label: '${state.money((totalTarget - totalSaved).clamp(0, double.infinity).toDouble())} to go', color: MoneeColors.amber, icon: Icons.timelapse_rounded),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (active.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 60),
              child: EmptyState(
                icon: Icons.flag_rounded,
                title: 'No goals yet',
                message: 'Save for a trip, track money you lent, or plan repayments. Every contribution is recorded as a real transaction.',
                actionLabel: 'Create a goal',
                onAction: () => _openEditor(context),
              ),
            )
          else
            for (final goal in active) ...[
              _GoalCard(goal: goal),
              const SizedBox(height: 14),
            ],
          if (archived.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('ARCHIVED GOALS', style: context.texts.labelSmall?.copyWith(letterSpacing: 0.9)),
            const SizedBox(height: 10),
            for (final goal in archived) ...[
              _GoalCard(goal: goal),
              const SizedBox(height: 12),
            ],
          ],
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  final Goal goal;
  const _GoalCard({required this.goal});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final saved = state.goalProgress(goal);
    final progress = goal.target > 0 ? (saved / goal.target).clamp(0.0, 1.0).toDouble() : 0.0;
    final color = Color(goal.color);
    final done = saved >= goal.target && goal.target > 0;
    return GlassCard(
      radius: 26,
      padding: const EdgeInsets.all(16),
      onTap: () {
        Haptics.tap();
        Navigator.of(context).push(RecedePageRoute<void>(builder: (_) => GoalDetailScreen(goalId: goal.id)));
      },
      child: Row(
        children: [
          MoneeRingProgress(
            progress: progress,
            size: 70,
            strokeWidth: 7,
            color: color,
            gradient: LinearGradient(colors: [color, Color.lerp(color, MoneeColors.indigo, 0.5)!]),
            child: Icon(iconFor(goal.icon), color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(goal.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.texts.titleMedium),
                    ),
                    if (goal.pinned) ...[
                      const SizedBox(width: 5),
                      Icon(Icons.push_pin_rounded, size: 13, color: color),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${state.money(saved)} of ${state.money(goal.target)}',
                  style: context.texts.bodySmall?.copyWith(fontSize: 12),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    TagBadge(label: goal.type.label, color: color),
                    if (goal.targetDate != null)
                      TagBadge(
                        label: goal.targetDate!.isBefore(DateTime.now()) && !done
                            ? 'Past due · ${state.formatDateShort(goal.targetDate!)}'
                            : 'By ${state.formatDateShort(goal.targetDate!)}',
                        color: goal.targetDate!.isBefore(DateTime.now()) && !done ? MoneeColors.coral : MoneeColors.sky,
                        icon: Icons.event_rounded,
                      ),
                    if (done) const TagBadge(label: 'Completed', color: MoneeColors.mintDeep, icon: Icons.celebration_rounded),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.colors.onSurfaceVariant),
        ],
      ),
    );
  }
}

class GoalDetailScreen extends StatelessWidget {
  final String goalId;
  const GoalDetailScreen({super.key, required this.goalId});

  Future<void> _openEntryDialog(BuildContext context, Goal goal, {required bool add}) async {
    final state = context.read<AppState>();
    final amountController = TextEditingController();
    final noteController = TextEditingController();
    String? accountId = state.accounts.isNotEmpty ? state.accounts.first.id : null;
    var busy = false;
    await showGlassSheet<void>(context, (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          Future<void> submit() async {
            if (busy) return;
            final amount = double.tryParse(amountController.text.replaceAll(',', '').trim());
            if (amount == null || amount <= 0) {
              Haptics.error();
              showMoneeSnack(sheetContext, 'Enter an amount above zero', error: true);
              return;
            }
            setSheetState(() => busy = true);
            await state.addGoalEntry(
              goal,
              amount: amount,
              add: add,
              accountId: accountId,
              note: noteController.text.trim(),
            );
            if (context.mounted) {
              Navigator.pop(sheetContext);
              Haptics.success();
            }
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(
                title: add ? goal.type.addLabel : goal.type.withdrawLabel,
                subtitle: add
                    ? 'This records an expense and adds to your goal progress.'
                    : 'This records income and reduces your goal progress.',
              ),
              MoneeTextField(
                controller: amountController,
                label: 'Amount',
                hint: '0.00',
                icon: Icons.attach_money_rounded,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                autofocus: true,
              ),
              const SizedBox(height: 12),
              MoneeTextField(
                controller: noteController,
                label: 'Note (optional)',
                hint: 'e.g. Monthly transfer',
                icon: Icons.notes_rounded,
              ),
              const FormSectionLabel('Account'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in state.accounts.where((a) => !a.archived))
                    ChoicePill(
                      label: '${a.name} · ${a.currency}',
                      icon: iconFor(a.icon),
                      color: Color(a.color),
                      selected: accountId == a.id,
                      onTap: () => setSheetState(() => accountId = a.id),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              GradientButton(
                label: add ? goal.type.addLabel : goal.type.withdrawLabel,
                icon: add ? Icons.add_rounded : Icons.remove_rounded,
                loading: busy,
                onPressed: submit,
              ),
              const SizedBox(height: 8),
            ],
          );
        },
      );
    });
    amountController.dispose();
    noteController.dispose();
  }

  Future<void> _openActions(BuildContext context, Goal goal) async {
    final state = context.read<AppState>();
    await showGlassSheet<void>(context, (sheetContext) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: goal.name, subtitle: goal.type.label),
          SettingTile(
            icon: Icons.edit_rounded,
            title: 'Edit goal',
            onTap: () {
              Navigator.pop(sheetContext);
              showGlassSheet<void>(context, (_) => _GoalEditorSheet(goal: goal));
            },
          ),
          SettingTile(
            icon: Icons.push_pin_rounded,
            title: goal.pinned ? 'Unpin goal' : 'Pin goal',
            subtitle: 'Pinned goals show first on your dashboard',
            onTap: () async {
              Navigator.pop(sheetContext);
              await state.saveGoal(goal.copyWith(pinned: !goal.pinned));
            },
          ),
          SettingTile(
            icon: goal.archived ? Icons.unarchive_rounded : Icons.archive_rounded,
            title: goal.archived ? 'Restore goal' : 'Archive goal',
            onTap: () async {
              Navigator.pop(sheetContext);
              await state.saveGoal(goal.copyWith(archived: !goal.archived));
              if (context.mounted) showMoneeSnack(context, goal.archived ? 'Goal restored' : 'Goal archived');
            },
          ),
          SettingTile(
            icon: Icons.delete_outline_rounded,
            title: 'Delete goal',
            subtitle: 'Its transactions stay, but are no longer linked',
            destructive: true,
            onTap: () async {
              Navigator.pop(sheetContext);
              final ok = await showConfirmDialog(
                context,
                title: 'Delete "${goal.name}"?',
                message: 'Linked contributions remain in your transaction history without the goal link.',
                confirmLabel: 'Delete goal',
                danger: true,
              );
              if (!ok || !context.mounted) return;
              final navigator = Navigator.of(context);
              await state.deleteGoal(goal.id);
              if (navigator.canPop()) navigator.pop();
              Haptics.medium();
            },
          ),
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    Goal? goal;
    for (final g in state.goals) {
      if (g.id == goalId) goal = g;
    }
    if (goal == null) {
      return AmbientScaffold(
        appBar: AppBar(
          leading: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Center(child: GlassIconButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop())),
          ),
          title: const Text('Goal'),
        ),
        body: const EmptyState(icon: Icons.flag_rounded, title: 'Goal not found', message: 'It may have been deleted.'),
      );
    }
    final g = goal;
    final saved = state.goalProgress(g);
    final progress = g.target > 0 ? saved / g.target : 0.0;
    final remaining = (g.target - saved).clamp(0.0, double.infinity).toDouble();
    final color = Color(g.color);
    final entries = state.goalTx(g.id)..sort((a, b) => b.date.compareTo(a.date));
    final daysLeft = g.targetDate == null ? null : state.dateOnly(g.targetDate!).difference(state.dateOnly(DateTime.now())).inDays;
    final monthlyNeeded = daysLeft != null && daysLeft > 0 ? remaining / (daysLeft / 30.0) : null;

    return AmbientScaffold(
      appBar: AppBar(
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(child: GlassIconButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop())),
        ),
        title: Text('Goal', style: context.texts.titleLarge),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: GlassIconButton(icon: Icons.more_horiz_rounded, onTap: () => _openActions(context, g)),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 40 + context.bottomInset),
        children: [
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
                      child: Icon(iconFor(g.icon), color: color, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(g.name, style: context.texts.headlineSmall),
                          const SizedBox(height: 4),
                          Text(g.type.label, style: context.texts.bodySmall),
                        ],
                      ),
                    ),
                    if (g.archived) const TagBadge(label: 'Archived', color: MoneeColors.slate),
                  ],
                ),
                const SizedBox(height: 22),
                MoneeRingProgress(
                  progress: progress,
                  size: 184,
                  strokeWidth: 15,
                  color: color,
                  gradient: LinearGradient(colors: [color, Color.lerp(color, MoneeColors.indigo, 0.55)!]),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${(progress * 100).clamp(0, 999).round()}%',
                          style: context.texts.displaySmall?.copyWith(fontFamily: 'Sora', fontSize: 34),
                        ),
                      ),
                      const SizedBox(height: 2),
                      SizedBox(
                        width: 118,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'of ${state.money(g.target)}',
                            maxLines: 1,
                            softWrap: false,
                            style: context.texts.bodySmall,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _GoalStat(
                        label: g.type == GoalType.borrowing ? 'Repaid so far' : 'Saved so far',
                        child: MoneyText(saved, style: context.texts.titleMedium?.copyWith(fontFamily: 'Sora')),
                      ),
                    ),
                    Expanded(
                      child: _GoalStat(
                        label: 'Target',
                        child: MoneyText(g.target, style: context.texts.titleMedium?.copyWith(fontFamily: 'Sora')),
                      ),
                    ),
                    Expanded(
                      child: _GoalStat(
                        label: 'Remaining',
                        child: MoneyText(remaining, style: context.texts.titleMedium?.copyWith(fontFamily: 'Sora', color: MoneeColors.indigo)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                MoneeProgressBar(value: progress, color: color, height: 10, trackColor: color.withValues(alpha: context.isDark ? 0.14 : 0.12)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(Icons.event_rounded, size: 14, color: context.colors.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        g.targetDate == null
                            ? 'No target date set'
                            : daysLeft == null
                                ? ''
                                : daysLeft > 0
                                    ? '${state.formatDate(g.targetDate!)} · $daysLeft day${daysLeft == 1 ? '' : 's'} left'
                                    : 'Target date passed by ${-daysLeft} day${daysLeft == -1 ? '' : 's'}',
                        style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                      ),
                    ),
                    if (monthlyNeeded != null && monthlyNeeded > 0 && saved < g.target) ...[
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 150),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            '${state.money(monthlyNeeded)}/mo needed',
                            maxLines: 1,
                            softWrap: false,
                            style: context.texts.bodySmall?.copyWith(fontSize: 11.5, fontWeight: FontWeight.w800, color: context.colors.onSurface),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (g.note.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: context.softSurface, borderRadius: BorderRadius.circular(14)),
                    child: Text(g.note, style: context.texts.bodySmall?.copyWith(color: context.colors.onSurface)),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: GradientButton(
                  label: g.type.addLabel,
                  icon: Icons.add_rounded,
                  height: 52,
                  onPressed: () => _openEntryDialog(context, g, add: true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SoftButton(
                  label: g.type.withdrawLabel,
                  icon: Icons.remove_rounded,
                  onPressed: () => _openEntryDialog(context, g, add: false),
                ),
              ),
            ],
          ),
          SectionHeader(title: 'Goal activity', subtitle: '${entries.length} linked transaction${entries.length == 1 ? '' : 's'}'),
          if (entries.isEmpty)
            GlassCard(
              padding: const EdgeInsets.all(18),
              child: Text(
                'No contributions yet. Use the buttons above and Monee will record a real transaction linked to this goal.',
                style: context.texts.bodySmall,
              ),
            )
          else
            GlassCard(
              radius: 24,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < entries.length; i++) ...[
                    TransactionTile(
                      tx: entries[i],
                      showDate: true,
                      onTap: () {
                        Haptics.tap();
                        Navigator.of(context).push(
                          RecedePageRoute<void>(stack: true, builder: (_) => TransactionDetailScreen(txId: entries[i].id)),
                        );
                      },
                    ),
                    if (i != entries.length - 1)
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
}

class _GoalStat extends StatelessWidget {
  final String label;
  final Widget child;
  const _GoalStat({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: context.texts.labelSmall?.copyWith(fontSize: 11)),
        const SizedBox(height: 5),
        FittedBox(fit: BoxFit.scaleDown, child: child),
      ],
    );
  }
}

class _GoalEditorSheet extends StatefulWidget {
  final Goal? goal;
  const _GoalEditorSheet({this.goal});

  @override
  State<_GoalEditorSheet> createState() => _GoalEditorSheetState();
}

class _GoalEditorSheetState extends State<_GoalEditorSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _targetController;
  late final TextEditingController _noteController;
  GoalType _type = GoalType.savings;
  DateTime? _targetDate;
  int _colorValue = 0xFF7C5CFF;
  String _icon = 'flag';
  bool _pinned = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final g = widget.goal;
    _nameController = TextEditingController(text: g?.name ?? '');
    _targetController = TextEditingController(
      text: g == null ? '' : (g.target == g.target.roundToDouble() ? g.target.toStringAsFixed(0) : g.target.toStringAsFixed(2)),
    );
    _noteController = TextEditingController(text: g?.note ?? '');
    if (g != null) {
      _type = g.type;
      _targetDate = g.targetDate;
      _colorValue = g.color;
      _icon = g.icon;
      _pinned = g.pinned;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _targetController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate ?? DateTime.now().add(const Duration(days: 90)),
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _targetDate = picked);
  }

  Future<void> _save() async {
    if (_saving) return;
    final state = context.read<AppState>();
    final name = _nameController.text.trim();
    final target = double.tryParse(_targetController.text.replaceAll(',', '').trim());
    if (name.isEmpty) {
      Haptics.error();
      showMoneeSnack(context, 'Give the goal a name', error: true);
      return;
    }
    if (target == null || target <= 0) {
      Haptics.error();
      showMoneeSnack(context, 'Enter a target above zero', error: true);
      return;
    }
    setState(() => _saving = true);
    final existing = widget.goal;
    final goal = Goal(
      id: existing?.id ?? state.newId(),
      name: name,
      target: target,
      type: _type,
      targetDate: _targetDate,
      color: _colorValue,
      icon: _icon,
      note: _noteController.text.trim(),
      pinned: _pinned,
      archived: existing?.archived ?? false,
      createdAt: existing?.createdAt ?? DateTime.now(),
    );
    await state.saveGoal(goal);
    if (!mounted) return;
    final navigator = Navigator.of(context);
    navigator.pop();
    Haptics.success();
    showMoneeSnack(navigator.context, existing == null ? 'Goal created' : 'Goal updated');
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.goal != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: editing ? 'Edit goal' : 'New goal',
          subtitle: 'Set a target and Monee records each contribution as a real transaction.',
        ),
        MoneeTextField(
          controller: _nameController,
          label: 'Goal name',
          hint: 'e.g. Japan trip',
          icon: Icons.flag_rounded,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 12),
        MoneeTextField(
          controller: _targetController,
          label: 'Target amount',
          hint: '0.00',
          icon: Icons.attach_money_rounded,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
        ),
        const FormSectionLabel('Goal type'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in GoalType.values)
              ChoicePill(
                label: t.label,
                icon: t == GoalType.savings ? Icons.savings_rounded : (t == GoalType.lending ? Icons.handshake_rounded : Icons.request_quote_rounded),
                selected: _type == t,
                onTap: () => setState(() => _type = t),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _pickDate,
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: context.softSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.colors.outline.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.event_rounded, size: 17, color: context.colors.onSurfaceVariant),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _targetDate == null ? 'Target date (optional)' : 'Target · ${context.read<AppState>().formatDate(_targetDate!)}',
                          style: context.texts.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_targetDate != null) ...[
              const SizedBox(width: 8),
              GlassIconButton(icon: Icons.close_rounded, size: 40, iconSize: 18, onTap: () => setState(() => _targetDate = null)),
            ],
          ],
        ),
        const SizedBox(height: 12),
        MoneeTextField(
          controller: _noteController,
          label: 'Note (optional)',
          hint: 'Why this goal matters…',
          icon: Icons.notes_rounded,
          maxLines: 2,
        ),
        const FormSectionLabel('Colour'),
        ColorPickerRow(
          selectedValue: _colorValue,
          onSelected: (value) => setState(() => _colorValue = value),
        ),
        const FormSectionLabel('Icon'),
        IconPickerGrid(
          selected: _icon,
          icons: kGoalIcons,
          color: Color(_colorValue),
          onSelected: (value) => setState(() => _icon = value),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text('Pin to top', style: context.texts.titleSmall),
          subtitle: Text('Show this goal first on your dashboard', style: context.texts.bodySmall),
          value: _pinned,
          onChanged: (value) {
            Haptics.tap();
            setState(() => _pinned = value);
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: SoftButton(label: 'Cancel', onPressed: () => Navigator.pop(context))),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: GradientButton(
                label: editing ? 'Save goal' : 'Create goal',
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
