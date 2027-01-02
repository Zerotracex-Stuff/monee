import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../theme/ambient_background.dart';
import '../theme/app_theme.dart';
import '../widgets/recede_route.dart';
import '../widgets/ui.dart';

Future<void> openHomeCustomization(BuildContext context) {
  Haptics.tap();
  return Navigator.of(context).push(
    RecedePageRoute<void>(builder: (_) => const HomeCustomizeScreen()),
  );
}

List<String> _normalizedHomeOrder(List<String> raw) {
  final order = <String>[];
  for (final key in [...raw, ...kHomeSectionKeys]) {
    if (kHomeSectionKeys.contains(key) && !order.contains(key)) order.add(key);
  }
  return order;
}

String _sectionTitle(String key) {
  return switch (key) {
    'balance' => 'Total balance',
    'accounts' => 'Account balances',
    'figures' => 'Monthly figures',
    'safeToSpend' => 'Safe to spend',
    'budgets' => 'Budgets',
    'insights' => 'Insights',
    'goals' => 'Goals',
    'upcoming' => 'Upcoming & unpaid',
    'recent' => 'Recent activity',
    _ => key,
  };
}

String _sectionSubtitle(String key) {
  return switch (key) {
    'balance' => 'Main balance card with income, expenses and 14-day trend',
    'accounts' => 'Horizontally scrolling balance cards for your accounts',
    'figures' => 'Net this month and active accounts cards',
    'safeToSpend' => 'Today’s allowance and the cash-flow forecast sheet',
    'budgets' => 'Budget progress cards',
    'insights' => 'Income, spending, net, monthly trend and top categories',
    'goals' => 'Savings goal rings',
    'upcoming' => 'Unpaid and scheduled items, with one-tap posting of due recurring entries',
    'recent' => 'Latest transactions',
    _ => '',
  };
}

IconData _sectionIcon(String key) {
  return switch (key) {
    'balance' => Icons.account_balance_wallet_rounded,
    'accounts' => Icons.credit_card_rounded,
    'figures' => Icons.bar_chart_rounded,
    'safeToSpend' => Icons.savings_rounded,
    'budgets' => Icons.donut_large_rounded,
    'insights' => Icons.insights_rounded,
    'goals' => Icons.flag_rounded,
    'upcoming' => Icons.schedule_rounded,
    'recent' => Icons.receipt_long_rounded,
    _ => Icons.widgets_rounded,
  };
}

class HomeCustomizeScreen extends StatelessWidget {
  const HomeCustomizeScreen({super.key});

  List<String> _selectedIds(List<String>? explicit, List<Account> eligible) {
    if (explicit == null) return eligible.map((a) => a.id).toList();
    return eligible.where((a) => explicit.contains(a.id)).map((a) => a.id).toList();
  }

  void _toggleSection(AppState state, String key, bool value) {
    Haptics.tap();
    state.updateSettings(
      state.settings.copyWith(
        homeSections: {...state.settings.homeSections, key: value},
      ),
    );
  }

  void _reorder(AppState state, int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final order = _normalizedHomeOrder(state.settings.homeSectionOrder);
    if (oldIndex < 0 || oldIndex >= order.length) return;
    final moved = order.removeAt(oldIndex);
    order.insert(newIndex.clamp(0, order.length), moved);
    Haptics.tap();
    state.updateSettings(state.settings.copyWith(homeSectionOrder: order));
  }

  Future<void> _setAccount(
    AppState state,
    Account account,
    List<Account> eligible, {
    required bool total,
    required bool include,
  }) async {
    Haptics.tap();
    final explicit = total ? state.settings.homeTotalAccountIds : state.settings.homeStripAccountIds;
    final selected = <String>{..._selectedIds(explicit, eligible)};
    if (include) {
      selected.add(account.id);
    } else {
      selected.remove(account.id);
    }
    final next = eligible.where((a) => selected.contains(a.id)).map((a) => a.id).toList();
    final allSelected = eligible.isNotEmpty && next.length == eligible.length;
    final value = allSelected ? null : next;
    await state.updateSettings(
      state.settings.copyWith(
        homeTotalAccountIds: total ? value : state.settings.homeTotalAccountIds,
        homeStripAccountIds: total ? state.settings.homeStripAccountIds : value,
      ),
    );
  }

  Future<void> _reset(AppState state) async {
    Haptics.medium();
    await state.updateSettings(
      state.settings.copyWith(
        homeSections: {for (final key in kHomeSectionKeys) key: true},
        homeSectionOrder: kHomeSectionKeys,
        homeTotalAccountIds: null,
        homeStripAccountIds: null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final settings = state.settings;
    final order = _normalizedHomeOrder(settings.homeSectionOrder);
    final eligible = state.accounts.where((a) => !a.archived).toList(growable: false);
    final totalIds = _selectedIds(settings.homeTotalAccountIds, eligible).toSet();
    final stripIds = _selectedIds(settings.homeStripAccountIds, eligible).toSet();
    final hiddenCount = eligible.where((a) => !totalIds.contains(a.id)).length;

    return AmbientScaffold(
      appBar: AppBar(
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(
            child: GlassIconButton(
              icon: SheetSurface.of(context) ? Icons.close_rounded : Icons.arrow_back_rounded,
              tooltip: SheetSurface.of(context) ? 'Close' : 'Back',
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
        title: Text('Customize Home', style: context.texts.titleLarge),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton(
              onPressed: () => _reset(state),
              child: Text(
                'Reset',
                style: context.texts.labelLarge?.copyWith(color: context.colors.primary),
              ),
            ),
          ),
        ],
      ),
      body: ReorderableListView.builder(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 40 + context.bottomInset),
        buildDefaultDragHandles: false,
        onReorder: (oldIndex, newIndex) => _reorder(state, oldIndex, newIndex),
        proxyDecorator: (child, index, animation) => Material(color: Colors.transparent, child: child),
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Choose what appears on Home and drag the handle to rearrange sections. Changes save as you go.',
              style: context.texts.bodySmall?.copyWith(height: 1.45),
            ),
            const SizedBox(height: 6),
            Text(
              'Turn a section off to keep it here without showing it on Home.',
              style: context.texts.bodySmall?.copyWith(height: 1.45, fontSize: 11.5),
            ),
            const SizedBox(height: 16),
          ],
        ),
        itemCount: order.length,
        itemBuilder: (context, index) {
          final key = order[index];
          final visible = settings.homeSections[key] ?? true;
          return _SectionTile(
            key: ValueKey('home_section_$key'),
            sectionKey: key,
            index: index,
            visible: visible,
            onChanged: (value) => _toggleSection(state, key, value),
          );
        },
        footer: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
              child: Text(
                'ACCOUNTS ON HOME',
                style: context.texts.labelSmall?.copyWith(
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(
                'Pick which accounts add up to your Home total balance and which appear in the scrolling account strip. Hidden savings stay hidden until revealed.',
                style: context.texts.bodySmall?.copyWith(height: 1.45, fontSize: 11.5),
              ),
            ),
            if (eligible.isEmpty)
              GlassCard(
                radius: 22,
                padding: const EdgeInsets.all(16),
                child: Text('No active accounts yet. Add one from Accounts to customize them here.', style: context.texts.bodySmall),
              )
            else
              GlassCard(
                radius: 22,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const SizedBox(width: 44),
                        Expanded(
                          child: Text(
                            'Account',
                            style: context.texts.labelSmall?.copyWith(
                              color: context.colors.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 44,
                          child: Center(
                            child: Text(
                              'Total',
                              style: context.texts.labelSmall?.copyWith(
                                color: context.colors.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        SizedBox(
                          width: 44,
                          child: Center(
                            child: Text(
                              'Strip',
                              style: context.texts.labelSmall?.copyWith(
                                color: context.colors.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(height: 1, color: context.hairline),
                    for (var i = 0; i < eligible.length; i++) ...[
                      _AccountChoiceRow(
                        account: eligible[i],
                        balanceText: state.money(
                          state.accountBalance(eligible[i].id),
                          currency: eligible[i].currency,
                        ),
                        inTotal: totalIds.contains(eligible[i].id),
                        inStrip: stripIds.contains(eligible[i].id),
                        onTotal: (include) => _setAccount(state, eligible[i], eligible, total: true, include: include),
                        onStrip: (include) => _setAccount(state, eligible[i], eligible, total: false, include: include),
                      ),
                      if (i != eligible.length - 1) Container(height: 1, color: context.hairline),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
              child: Text(
                hiddenCount > 0
                    ? '$hiddenCount account${hiddenCount == 1 ? '' : 's'} left out of the Home total.'
                    : 'All active accounts are included in the Home total.',
                style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTile extends StatelessWidget {
  final String sectionKey;
  final int index;
  final bool visible;
  final ValueChanged<bool> onChanged;

  const _SectionTile({
    super.key,
    required this.sectionKey,
    required this.index,
    required this.visible,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: context.softSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.hairline),
          ),
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Row(
            children: [
              Opacity(
                opacity: visible ? 1 : 0.5,
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: context.colors.primary.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(_sectionIcon(sectionKey), size: 19, color: context.colors.primary),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Opacity(
                  opacity: visible ? 1 : 0.55,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_sectionTitle(sectionKey), style: context.texts.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        _sectionSubtitle(sectionKey),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.texts.bodySmall?.copyWith(fontSize: 11.5, height: 1.3),
                      ),
                    ],
                  ),
                ),
              ),
              Transform.scale(
                scale: 0.82,
                child: Switch(value: visible, onChanged: onChanged),
              ),
              ReorderableDragStartListener(
                index: index,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(Icons.drag_handle_rounded, size: 22, color: context.colors.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountChoiceRow extends StatelessWidget {
  final Account account;
  final String balanceText;
  final bool inTotal;
  final bool inStrip;
  final ValueChanged<bool> onTotal;
  final ValueChanged<bool> onStrip;

  const _AccountChoiceRow({
    required this.account,
    required this.balanceText,
    required this.inTotal,
    required this.inStrip,
    required this.onTotal,
    required this.onStrip,
  });

  @override
  Widget build(BuildContext context) {
    final color = Color(account.color);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(iconFor(account.icon), size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  account.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.texts.titleSmall?.copyWith(fontSize: 13.5),
                ),
                const SizedBox(height: 1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${account.currency} · $balanceText',
                    maxLines: 1,
                    softWrap: false,
                    style: context.texts.bodySmall?.copyWith(fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          SizedBox(
            width: 44,
            child: Center(
              child: _RoundCheck(
                value: inTotal,
                label: '${account.name} in total balance',
                onChanged: onTotal,
              ),
            ),
          ),
          const SizedBox(width: 2),
          SizedBox(
            width: 44,
            child: Center(
              child: _RoundCheck(
                value: inStrip,
                label: '${account.name} in account strip',
                onChanged: onStrip,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundCheck extends StatelessWidget {
  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;

  const _RoundCheck({required this.value, required this.label, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      checked: value,
      label: label,
      child: Tooltip(
        message: label,
        child: InkResponse(
          onTap: () => onChanged(!value),
          radius: 22,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: value ? context.colors.primary : Colors.transparent,
              border: Border.all(
                color: value ? context.colors.primary : context.colors.outline,
                width: 1.5,
              ),
            ),
            child: value
                ? Icon(Icons.check_rounded, size: 19, color: context.colors.onPrimary)
                : null,
          ),
        ),
      ),
    );
  }
}
