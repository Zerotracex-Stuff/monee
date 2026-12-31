import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/currency.dart';
import '../data/models.dart';
import '../theme/ambient_background.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key});

  Future<void> _openEditor(BuildContext context, {Account? account}) async {
    Haptics.tap();
    await showGlassSheet<void>(context, (_) => _AccountEditorSheet(account: account));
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
          child: Center(child: GlassIconButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop())),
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              MoneyText(
                balance,
                currency: account.currency,
                compact: true,
                style: context.texts.titleMedium?.copyWith(
                  fontFamily: 'Sora',
                  color: balance < 0 ? MoneeColors.coral : context.colors.onSurface,
                ),
              ),
              if (account.currency != base)
                Text(
                  '≈ ${state.compactMoney(state.toBase(balance, account.currency))}',
                  style: context.texts.bodySmall?.copyWith(fontSize: 10.5),
                ),
            ],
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
