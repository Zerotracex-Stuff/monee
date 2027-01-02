import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/currency.dart';
import '../data/models.dart';
import '../theme/ambient_background.dart';
import '../theme/app_theme.dart';
import '../widgets/recede_route.dart';
import '../widgets/ui.dart';

class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key});

  Future<void> _openEditor(BuildContext context, {Account? account}) async {
    Haptics.tap();
    await showGlassSheet<void>(context, (_) => _AccountEditorSheet(account: account));
  }

  Future<void> _openBalanceCorrection(BuildContext context, Account account) async {
    Haptics.tap();
    await showGlassSheet<void>(context, (_) => _BalanceCorrectionSheet(account: account));
  }

  Future<void> _confirmDelete(BuildContext context, Account account) async {
    final state = context.read<AppState>();
    final ok = await showConfirmDialog(
      context,
      title: 'Delete "${account.name}"?',
      message: 'Transactions in this account will be moved to another account. This cannot be undone.',
      confirmLabel: 'Delete account',
      danger: true,
    );
    if (!ok || !context.mounted) return;
    final done = await state.deleteAccount(account.id);
    if (!context.mounted) return;
    if (done) {
      Haptics.medium();
      showMoneeSnack(context, 'Account deleted');
    } else {
      showMoneeSnack(context, 'Keep at least one account', error: true);
    }
  }

  Future<void> _openActions(BuildContext context, Account account) async {
    final state = context.read<AppState>();
    await showGlassSheet<void>(context, (sheetContext) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: account.name, subtitle: '${account.currency} · ${currencyName(account.currency)}'),
          SettingTile(
            icon: Icons.tune_rounded,
            title: 'Update current balance',
            subtitle: 'Enter your latest remaining balance and post the difference',
            iconColor: MoneeColors.mintDeep,
            onTap: () {
              Navigator.pop(sheetContext);
              _openBalanceCorrection(context, account);
            },
          ),
          SettingTile(
            icon: Icons.edit_rounded,
            title: 'Edit account',
            onTap: () {
              Navigator.pop(sheetContext);
              _openEditor(context, account: account);
            },
          ),
          SettingTile(
            icon: account.archived ? Icons.unarchive_rounded : Icons.archive_rounded,
            title: account.archived ? 'Restore account' : 'Archive account',
            subtitle: account.archived ? 'Show it in the active list again' : 'Hide it from pickers without deleting history',
            onTap: () async {
              Navigator.pop(sheetContext);
              await state.saveAccount(account.copyWith(archived: !account.archived));
              if (context.mounted) showMoneeSnack(context, account.archived ? 'Account restored' : 'Account archived');
            },
          ),
          SettingTile(
            icon: Icons.delete_outline_rounded,
            title: 'Delete account',
            destructive: true,
            onTap: () {
              Navigator.pop(sheetContext);
              _confirmDelete(context, account);
            },
          ),
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final active = state.accounts.where((a) => !a.archived).toList();
    final archived = state.accounts.where((a) => a.archived).toList();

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
        title: Text('Accounts', style: context.texts.titleLarge),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: GlassIconButton(icon: Icons.add_rounded, tooltip: 'Add account', onTap: () => _openEditor(context)),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 40 + context.bottomInset),
        children: [
          // Total card
          GlassCard(
            radius: 28,
            padding: const EdgeInsets.all(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF10333B), Color(0xFF172850), Color(0xFF2A1B52)],
            ),
            borderColor: Colors.white.withValues(alpha: 0.16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'NET WORTH ACROSS ACCOUNTS',
                  style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.1),
                ),
                const SizedBox(height: 10),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: MoneyText(
                    state.totalBalanceBase,
                    style: const TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 36,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.8,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Converted to ${state.settings.baseCurrency} using your saved rates · ${active.length} active account${active.length == 1 ? '' : 's'}',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.62), fontSize: 12, fontWeight: FontWeight.w600, height: 1.35),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: Text('Your accounts', style: context.texts.titleMedium)),
              TextButton.icon(
                onPressed: () => _openEditor(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New account'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (active.isEmpty)
            GlassCard(
              padding: const EdgeInsets.all(20),
              child: Text('No active accounts. Add one to start tracking.', style: context.texts.bodySmall),
            )
          else
            for (final account in active) ...[
              _AccountCard(
                account: account,
                onTap: () => _openEditor(context, account: account),
                onMore: () => _openActions(context, account),
              ),
              const SizedBox(height: 12),
            ],
          if (archived.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text('ARCHIVED', style: context.texts.labelSmall?.copyWith(letterSpacing: 0.9)),
            const SizedBox(height: 10),
            for (final account in archived) ...[
              _AccountCard(
                account: account,
                onTap: () => _openEditor(context, account: account),
                onMore: () => _openActions(context, account),
              ),
              const SizedBox(height: 12),
            ],
          ],
          const SizedBox(height: 8),
          Text(
            'Account balances are your starting balance plus every paid income and expense. Transfers move money between accounts automatically.',
            style: context.texts.bodySmall?.copyWith(fontSize: 11.5, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  final Account account;
  final VoidCallback onTap;
  final VoidCallback onMore;

  const _AccountCard({required this.account, required this.onTap, required this.onMore});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final balance = state.accountBalance(account.id);
    final color = Color(account.color);
    final txCount = state.transactions.where((t) => t.accountId == account.id).length;
    final base = state.settings.baseCurrency;
    return GlassCard(
      radius: 24,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(iconFor(account.icon), color: color, size: 24),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(account.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.texts.titleMedium),
                const SizedBox(height: 3),
                Text(
                  '${currencySymbol(account.currency)} ${account.currency} · $txCount transaction${txCount == 1 ? '' : 's'}',
                  style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: MoneyText(
                    balance,
                    currency: account.currency,
                    compact: true,
                    style: context.texts.titleMedium?.copyWith(
                      fontFamily: 'Sora',
                      color: balance < 0 ? MoneeColors.coral : context.colors.onSurface,
                    ),
                  ),
                ),
                if (account.currency != base)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      '≈ ${state.money(state.toBase(balance, account.currency))}',
                      style: context.texts.bodySmall?.copyWith(fontSize: 10.5),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onMore,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(Icons.more_vert_rounded, size: 19, color: context.colors.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountEditorSheet extends StatefulWidget {
  final Account? account;
  const _AccountEditorSheet({this.account});

  @override
  State<_AccountEditorSheet> createState() => _AccountEditorSheetState();
}

class _AccountEditorSheetState extends State<_AccountEditorSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _balanceController;
  String _currency = 'USD';
  String _icon = 'wallet';
  int _colorValue = 0xFF2EC4A0;
  bool _archived = false;
  bool _saving = false;

  static const _icons = [
    'wallet',
    'bank',
    'savings',
    'card',
    'payments',
    'money',
    'phone',
    'store',
    'flight',
    'home',
    'work',
    'currency_exchange',
    'shield',
    'star',
    'premium',
    'business',
  ];

  @override
  void initState() {
    super.initState();
    final a = widget.account;
    _nameController = TextEditingController(text: a?.name ?? '');
    _balanceController = TextEditingController(
      text: a == null ? '' : (a.initialBalance == a.initialBalance.roundToDouble() ? a.initialBalance.toStringAsFixed(0) : a.initialBalance.toStringAsFixed(2)),
    );
    if (a != null) {
      _currency = a.currency;
      _icon = a.icon;
      _colorValue = a.color;
      _archived = a.archived;
    } else {
      final state = context.read<AppState>();
      _currency = state.settings.baseCurrency;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final state = context.read<AppState>();
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      Haptics.error();
      showMoneeSnack(context, 'Give the account a name', error: true);
      return;
    }
    final balance = double.tryParse(_balanceController.text.replaceAll(',', '').trim()) ?? 0;
    setState(() => _saving = true);
    final existing = widget.account;
    final account = Account(
      id: existing?.id ?? state.newId(),
      name: name,
      icon: _icon,
      color: _colorValue,
      currency: _currency,
      initialBalance: balance,
      sortOrder: existing?.sortOrder ?? (state.accounts.isEmpty ? 0 : state.accounts.map((a) => a.sortOrder).reduce((a, b) => a > b ? a : b) + 1),
      archived: _archived,
      createdAt: existing?.createdAt ?? DateTime.now(),
    );
    await state.saveAccount(account);
    if (!mounted) return;
    final navigator = Navigator.of(context);
    navigator.pop();
    Haptics.success();
    showMoneeSnack(navigator.context, existing == null ? 'Account added' : 'Account updated');
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.account != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: editing ? 'Edit account' : 'New account',
          subtitle: editing ? 'Update the name, colour, icon or starting balance.' : 'Add a wallet, bank, card or cash account.',
        ),
        MoneeTextField(
          controller: _nameController,
          label: 'Account name',
          hint: 'e.g. Everyday Checking',
          icon: Icons.account_balance_wallet_rounded,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 12),
        MoneeTextField(
          controller: _balanceController,
          label: editing ? 'Starting balance' : 'Current balance',
          hint: '0.00',
          icon: Icons.attach_money_rounded,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          textInputAction: TextInputAction.done,
        ),
        const FormSectionLabel('Currency'),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: context.softSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.colors.outline.withValues(alpha: 0.35)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: kCurrencies.any((c) => c.code == _currency) ? _currency : 'USD',
              isExpanded: true,
              borderRadius: BorderRadius.circular(18),
              dropdownColor: context.isDark ? const Color(0xFF121A2C) : Colors.white,
              items: [
                for (final c in kCurrencies)
                  DropdownMenuItem(
                    value: c.code,
                    child: Text('${c.code} · ${c.symbol} ${c.name}', overflow: TextOverflow.ellipsis, style: context.texts.bodyMedium),
                  ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _currency = value);
              },
            ),
          ),
        ),
        const FormSectionLabel('Colour'),
        ColorPickerRow(
          selectedValue: _colorValue,
          onSelected: (value) => setState(() => _colorValue = value),
        ),
        const FormSectionLabel('Icon'),
        IconPickerGrid(
          selected: _icon,
          icons: _icons,
          color: Color(_colorValue),
          onSelected: (value) => setState(() => _icon = value),
        ),
        if (editing) ...[
          const SizedBox(height: 8),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text('Archived', style: context.texts.titleSmall),
            subtitle: Text('Hide from pickers but keep its history', style: context.texts.bodySmall),
            value: _archived,
            onChanged: (value) {
              Haptics.tap();
              setState(() => _archived = value);
            },
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: SoftButton(label: 'Cancel', onPressed: () => Navigator.pop(context)),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: GradientButton(
                label: editing ? 'Save account' : 'Add account',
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


class _BalanceCorrectionSheet extends StatefulWidget {
  final Account account;
  const _BalanceCorrectionSheet({required this.account});

  @override
  State<_BalanceCorrectionSheet> createState() => _BalanceCorrectionSheetState();
}

class _BalanceCorrectionSheetState extends State<_BalanceCorrectionSheet> {
  late final TextEditingController _balanceController;
  final TextEditingController _noteController = TextEditingController();
  bool _saving = false;

  static String _initialBalance(double value) {
    final rounded = (value * 100).round() / 100;
    if (rounded == rounded.roundToDouble()) return rounded.toStringAsFixed(0);
    return rounded.toStringAsFixed(2);
  }

  @override
  void initState() {
    super.initState();
    final current = context.read<AppState>().accountBalance(widget.account.id);
    _balanceController = TextEditingController(text: _initialBalance(current));
  }

  @override
  void dispose() {
    _balanceController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  double? get _entered => double.tryParse(_balanceController.text.replaceAll(',', '').trim());

  Future<void> _apply() async {
    if (_saving) return;
    final target = _entered;
    if (target == null || !target.isFinite) {
      Haptics.error();
      showMoneeSnack(context, 'Enter a valid remaining balance', error: true);
      return;
    }
    final state = context.read<AppState>();
    final navigator = Navigator.of(context);
    final messenger = navigator.context;
    setState(() => _saving = true);
    final tx = await state.correctAccountBalance(
      widget.account.id,
      target,
      note: _noteController.text,
    );
    if (!mounted) return;
    if (tx == null) {
      setState(() => _saving = false);
      Haptics.tap();
      showMoneeSnack(context, 'Balance already matches');
      return;
    }
    Haptics.success();
    navigator.pop();
    showMoneeSnack(messenger, 'Balance updated to ${state.money(target, currency: widget.account.currency)}');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final account = widget.account;
    final current = state.accountBalance(account.id);
    final entered = _entered;
    final diff = entered == null || !entered.isFinite ? null : entered - current;
    final unchanged = diff == null || diff.abs() < 0.005;
    final diffText = diff == null
        ? '—'
        : unchanged
            ? 'No change'
            : '${diff > 0 ? '+' : '-'}${state.money(diff.abs(), currency: account.currency)}';
    final diffColor = unchanged
        ? context.colors.onSurfaceVariant
        : (diff > 0 ? MoneeColors.mintDeep : MoneeColors.coral);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: 'Update current balance',
          subtitle: '${account.name} · enter what is actually left. Monee posts one balance correction for the difference so your history stays intact.',
        ),
        MoneeTextField(
          controller: _balanceController,
          label: 'Latest remaining balance',
          hint: '0.00',
          icon: Icons.account_balance_wallet_rounded,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          textInputAction: TextInputAction.next,
          autofocus: true,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        MoneeTextField(
          controller: _noteController,
          label: 'Note (optional)',
          hint: 'e.g. Counted cash in wallet',
          icon: Icons.notes_rounded,
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: 14),
        GlassCard(
          radius: 20,
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              _BalancePreviewRow(
                label: 'Balance in Monee',
                value: state.money(current, currency: account.currency),
                color: context.colors.onSurface,
              ),
              const SizedBox(height: 10),
              _BalancePreviewRow(
                label: 'Correction',
                value: diffText,
                color: diffColor,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'This keeps every past transaction and adds a paid “Balance correction” entry in Activity. Corrections are left out of budgets and spending insights.',
          style: context.texts.bodySmall?.copyWith(fontSize: 11.5, height: 1.45),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: SoftButton(label: 'Cancel', onPressed: _saving ? null : () => Navigator.pop(context)),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: GradientButton(
                label: 'Apply correction',
                icon: Icons.check_rounded,
                loading: _saving,
                onPressed: _saving ? null : _apply,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _BalancePreviewRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _BalancePreviewRow({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: context.texts.bodySmall?.copyWith(fontSize: 12)),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              style: context.texts.titleSmall?.copyWith(fontFamily: 'Sora', color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}
