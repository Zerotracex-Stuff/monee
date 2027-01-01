import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/currency.dart';
import '../data/models.dart';
import '../theme/ambient_background.dart';
import '../theme/app_theme.dart';
import '../widgets/recede_route.dart';
import '../widgets/ui.dart';
import 'categories_screen.dart';
import 'scan_pay_flow.dart';

class TransactionEditorScreen extends StatefulWidget {
  final String? txId;

  /// Optional values used when a message is shared into Monee or another
  /// screen wants the editor to open already filled in.
  final String? prefillTitle;
  final double? prefillAmount;
  final bool? prefillIncome;
  final String? prefillCategoryId;
  final String? prefillNote;

  const TransactionEditorScreen({
    super.key,
    this.txId,
    this.prefillTitle,
    this.prefillAmount,
    this.prefillIncome,
    this.prefillCategoryId,
    this.prefillNote,
  });

  @override
  State<TransactionEditorScreen> createState() => _TransactionEditorScreenState();
}

class _TransactionEditorScreenState extends State<TransactionEditorScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  bool _loaded = false;
  bool _editing = false;
  bool _saving = false;

  TxType _type = TxType.expense;
  String _categoryId = kFallbackExpenseCategory;
  String? _accountId;
  String? _toAccountId;
  DateTime _date = DateTime.now();
  bool _isPaid = true;
  Recurrence _recurrence = Recurrence.none;
  int _interval = 1;
  DateTime? _endDate;
  String? _photoPath;
  String? _originalPhotoPath;
  bool _excludeFromBudget = false;
  bool _categoryTouched = false;

  static const _primaryTypes = [TxType.expense, TxType.income, TxType.transfer];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final state = context.read<AppState>();
    final tx = widget.txId != null ? state.txById(widget.txId) : null;
    _editing = tx != null;
    if (tx != null) {
      _type = tx.type;
      _titleController.text = tx.title;
      _amountController.text = tx.amount.abs().toStringAsFixed(2);
      _noteController.text = tx.note;
      _categoryId = tx.categoryId;
      _accountId = tx.accountId;
      _date = tx.date;
      _isPaid = tx.isPaid;
      _recurrence = tx.recurrence;
      _interval = tx.interval < 1 ? 1 : tx.interval;
      _endDate = tx.endDate;
      _photoPath = tx.photoPath;
      _originalPhotoPath = tx.photoPath;
      _excludeFromBudget = tx.excludeFromBudget;
      _categoryTouched = true;
      _toAccountId = state.accounts.isNotEmpty
          ? state.accounts.firstWhere((a) => a.id != tx.accountId, orElse: () => state.accounts.first).id
          : null;
    } else {
      final activeAccounts = state.accounts.where((a) => !a.archived).toList();
      final fallback = activeAccounts.isNotEmpty ? activeAccounts.first : (state.accounts.isNotEmpty ? state.accounts.first : null);
      _accountId = fallback?.id;
      _toAccountId = activeAccounts.length > 1
          ? activeAccounts.firstWhere((a) => a.id != _accountId).id
          : (state.accounts.length > 1 ? state.accounts.firstWhere((a) => a.id != _accountId).id : null);
      _categoryId = state.categoryById(kFallbackExpenseCategory) != null
          ? kFallbackExpenseCategory
          : (_pickerCategories(state, TxType.expense).isNotEmpty ? _pickerCategories(state, TxType.expense).first.id : '');
      _date = DateTime.now();
      if (widget.prefillIncome != null) _type = widget.prefillIncome! ? TxType.income : TxType.expense;
      final prefillTitle = widget.prefillTitle?.trim() ?? '';
      if (prefillTitle.isNotEmpty) _titleController.text = prefillTitle;
      if (widget.prefillAmount != null && widget.prefillAmount! > 0) {
        _amountController.text = widget.prefillAmount!.abs().toStringAsFixed(2);
      }
      if ((widget.prefillNote ?? '').isNotEmpty) _noteController.text = widget.prefillNote!;
      final allowed = _pickerCategories(state, _type);
      final hintedId = widget.prefillCategoryId;
      if (hintedId != null && allowed.any((c) => c.id == hintedId)) {
        _categoryId = hintedId;
        _categoryTouched = true;
      } else if (prefillTitle.isNotEmpty) {
        final suggestion = state.suggestCategoryId(prefillTitle);
        if (allowed.any((c) => c.id == suggestion)) _categoryId = suggestion;
      }
      if (allowed.isNotEmpty && !allowed.any((c) => c.id == _categoryId)) {
        _categoryId = _defaultCategory(state, _type, allowed);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _recoverLostPhoto());
  }

  /// Android can destroy the activity while the camera is open. Ask the picker
  /// for the photo it captured so the receipt is not lost when we come back.
  Future<void> _recoverLostPhoto() async {
    try {
      final response = await ImagePicker().retrieveLostData();
      final file = response.file;
      if (response.isEmpty || file == null || !mounted) return;
      setState(() => _photoPath = file.path);
    } catch (_) {
      // No pending capture, or the picker is unavailable.
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  List<Category> _pickerCategories(AppState state, TxType type) {
    switch (type) {
      case TxType.expense:
      case TxType.upcoming:
      case TxType.subscription:
      case TxType.repetitive:
      case TxType.credit:
        return state.categories.where((c) => !c.isIncome && c.id != kTransferCategory && c.id != kBalanceCategory).toList();
      case TxType.income:
        return state.categories.where((c) => c.isIncome).toList();
      case TxType.debt:
        return state.categories.where((c) => c.isIncome || c.id == kDebtCategory).toList();
      case TxType.transfer:
        return const [];
    }
  }

  String _defaultCategory(AppState state, TxType type, List<Category> cats) {
    String? preferred;
    if (type == TxType.expense) preferred = kFallbackExpenseCategory;
    if (type == TxType.income) preferred = kFallbackIncomeCategory;
    if (type == TxType.credit) preferred = kDebtCategory;
    if (preferred != null && cats.any((c) => c.id == preferred)) return preferred;
    return cats.isNotEmpty ? cats.first.id : (type == TxType.income || type == TxType.debt ? kFallbackIncomeCategory : kFallbackExpenseCategory);
  }

  String _typeHint(TxType type) {
    switch (type) {
      case TxType.expense:
        return 'Money you spent. It leaves your account right away.';
      case TxType.income:
        return 'Money you received. It lands in your account right away.';
      case TxType.transfer:
        return 'Move money between two of your accounts, with automatic currency conversion.';
      case TxType.upcoming:
        return 'A bill or payment on a future date. Mark it paid when it clears.';
      case TxType.subscription:
        return 'A repeating subscription. Marking it paid schedules the next billing date.';
      case TxType.repetitive:
        return 'Recurring income or spending. Marking it paid schedules the next occurrence.';
      case TxType.credit:
        return 'Money you lent to someone. It leaves your account now and can be tracked as a loan.';
      case TxType.debt:
        return 'Money you borrowed. It enters your account now; repayments are expenses.';
    }
  }

  IconData _typeIcon(TxType type) {
    switch (type) {
      case TxType.expense:
        return Icons.arrow_upward_rounded;
      case TxType.income:
        return Icons.arrow_downward_rounded;
      case TxType.transfer:
        return Icons.swap_horiz_rounded;
      case TxType.upcoming:
        return Icons.schedule_rounded;
      case TxType.subscription:
        return Icons.autorenew_rounded;
      case TxType.repetitive:
        return Icons.event_repeat_rounded;
      case TxType.credit:
        return Icons.handshake_rounded;
      case TxType.debt:
        return Icons.request_quote_rounded;
    }
  }

  Color _typeColor(TxType type) {
    return switch (type) {
      TxType.expense => MoneeColors.coral,
      TxType.income => MoneeColors.mintDeep,
      TxType.upcoming => MoneeColors.amber,
      TxType.subscription => MoneeColors.indigo,
      TxType.repetitive => MoneeColors.sky,
      TxType.credit => MoneeColors.pink,
      TxType.debt => MoneeColors.amber,
      TxType.transfer => MoneeColors.sky,
    };
  }

  String _intervalUnit(Recurrence recurrence, int count) {
    return switch (recurrence) {
      Recurrence.daily => count == 1 ? 'day' : 'days',
      Recurrence.weekly => count == 1 ? 'week' : 'weeks',
      Recurrence.monthly => count == 1 ? 'month' : 'months',
      Recurrence.yearly => count == 1 ? 'year' : 'years',
      Recurrence.none => '',
    };
  }

  void _onTypeChanged(TxType type) {
    if (type == _type) return;
    Haptics.tap();
    final state = context.read<AppState>();
    setState(() {
      _type = type;
      if (type == TxType.transfer) {
        _categoryId = kTransferCategory;
        return;
      }
      if (type == TxType.subscription || type == TxType.repetitive) {
        if (_recurrence == Recurrence.none) _recurrence = Recurrence.monthly;
      }
      if (type == TxType.upcoming) {
        _recurrence = Recurrence.none;
        _endDate = null;
      }
      if (!_editing) {
        final isPendingType = type == TxType.upcoming || type == TxType.subscription || type == TxType.repetitive;
        _isPaid = !isPendingType;
      }
      final cats = _pickerCategories(state, type);
      if (cats.isNotEmpty && !cats.any((c) => c.id == _categoryId)) {
        _categoryId = _defaultCategory(state, type, cats);
      }
      _categoryTouched = false;
    });
  }

  void _onTitleChanged(String value) {
    if (_categoryTouched || _editing || _type == TxType.transfer) return;
    final state = context.read<AppState>();
    final suggestion = state.suggestCategoryId(value);
    if (suggestion.isNotEmpty && suggestion != _categoryId) {
      final allowed = _pickerCategories(state, _type);
      if (allowed.any((c) => c.id == suggestion)) {
        setState(() => _categoryId = suggestion);
      }
    }
  }

  void _applyTemplate(TxTemplate template) {
    Haptics.tap();
    final state = context.read<AppState>();
    setState(() {
      _type = template.type == TxType.income ? TxType.income : TxType.expense;
      _titleController.text = template.title;
      _amountController.text = template.amount.abs().toStringAsFixed(2);
      _noteController.text = template.note;
      if (state.categoryById(template.categoryId) != null) _categoryId = template.categoryId;
      if (state.accountById(template.accountId) != null) _accountId = template.accountId;
      _categoryTouched = true;
    });
  }

  Future<void> _scanAndPay() async {
    if (_saving) return;
    final navigator = Navigator.of(context);
    final tx = await runScanPayFlow(context);
    if (tx != null && mounted) navigator.pop();
  }

  Future<void> _pickImage() async {
    final source = await showGlassSheet<ImageSource>(context, (sheetContext) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHeader(
            title: 'Receipt photo',
            subtitle: 'Take a photo now or choose one from your gallery.',
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _SheetOption(
              icon: Icons.photo_camera_rounded,
              color: MoneeColors.mintDeep,
              title: 'Take photo',
              subtitle: 'Open the camera and snap the receipt',
              selected: false,
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _SheetOption(
              icon: Icons.photo_library_rounded,
              color: MoneeColors.indigo,
              title: 'Choose from gallery',
              subtitle: 'Pick a photo from your library',
              selected: false,
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
          ),
        ],
      );
    });
    if (source == null || !mounted) return;
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 82,
      );
      if (picked == null || !mounted) return;
      setState(() => _photoPath = picked.path);
      Haptics.tap();
    } catch (_) {
      if (mounted) {
        showMoneeSnack(
          context,
          source == ImageSource.camera ? 'Could not open the camera' : 'Could not open the photo picker',
          error: true,
        );
      }
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() => _date = DateTime(picked.year, picked.month, picked.day, _date.hour, _date.minute));
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_date),
    );
    if (picked == null || !mounted) return;
    setState(() => _date = DateTime(_date.year, _date.month, _date.day, picked.hour, picked.minute));
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? _date.add(const Duration(days: 30)),
      firstDate: _date,
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() => _endDate = picked);
  }

  Future<void> _openTypeSheet() async {
    final chosen = await showGlassSheet<TxType>(context, (sheetContext) {
      final selected = _type;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHeader(
            title: 'Transaction type',
            subtitle: 'Choose how this entry behaves in your ledger.',
          ),
          for (final type in TxType.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _SheetOption(
                icon: _typeIcon(type),
                color: _typeColor(type),
                title: type.label,
                subtitle: _typeHint(type),
                selected: type == selected,
                onTap: () => Navigator.of(sheetContext).pop(type),
              ),
            ),
        ],
      );
    });
    if (chosen != null && mounted) _onTypeChanged(chosen);
  }

  Future<void> _openAccountSheet({required bool to}) async {
    final state = context.read<AppState>();
    final accounts = state.accounts.where((a) => !a.archived && (!to || a.id != _accountId)).toList();
    final current = to ? _toAccountId : _accountId;
    final title = to ? 'To account' : (_type == TxType.transfer && !_editing ? 'From account' : 'Account');
    final chosen = await showGlassSheet<String>(context, (sheetContext) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: title),
          if (accounts.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('No other accounts available.', style: sheetContext.texts.bodySmall),
            ),
          for (final account in accounts)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _SheetOption(
                icon: iconFor(account.icon),
                color: Color(account.color),
                title: account.name,
                subtitle: '${account.currency} · ${state.money(state.accountBalance(account.id), currency: account.currency)}',
                selected: account.id == current,
                onTap: () => Navigator.of(sheetContext).pop(account.id),
              ),
            ),
        ],
      );
    });
    if (chosen == null || !mounted) return;
    setState(() {
      if (to) {
        _toAccountId = chosen;
      } else {
        _accountId = chosen;
        if (_toAccountId == chosen) {
          final other = state.accounts.where((a) => a.id != chosen).toList();
          _toAccountId = other.isNotEmpty ? other.first.id : null;
        }
      }
    });
  }

  Future<void> _openRepeatSheet() async {
    await showGlassSheet<void>(context, (_) {
      return StatefulBuilder(
        builder: (sheetContext, setSheet) {
          void update(VoidCallback fn) {
            if (!mounted) return;
            setState(fn);
            if (sheetContext.mounted) setSheet(() {});
          }

          final state = context.read<AppState>();
          final unit = _intervalUnit(_recurrence, _interval);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetHeader(
                title: 'Repeat',
                subtitle: 'Schedule this transaction to recur automatically.',
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final recurrence in Recurrence.values)
                    ChoicePill(
                      label: recurrence.label,
                      selected: _recurrence == recurrence,
                      onTap: () => update(() {
                        _recurrence = recurrence;
                        if (recurrence == Recurrence.none) _endDate = null;
                      }),
                    ),
                ],
              ),
              if (_recurrence != Recurrence.none) ...[
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Repeat every',
                        style: context.texts.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                      ),
                    ),
                    _StepperValue(
                      value: _interval,
                      onMinus: _interval > 1 ? () => update(() => _interval--) : null,
                      onPlus: _interval < 365 ? () => update(() => _interval++) : null,
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 46,
                      child: Text(unit, style: context.texts.bodySmall),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _TapField(
                        icon: Icons.event_busy_rounded,
                        label: _endDate == null ? 'No end date' : 'Until ${state.formatDate(_endDate!)}',
                        onTap: () async {
                          await _pickEndDate();
                          if (sheetContext.mounted) setSheet(() {});
                        },
                      ),
                    ),
                    if (_endDate != null) ...[
                      const SizedBox(width: 8),
                      GlassIconButton(
                        icon: Icons.close_rounded,
                        size: 40,
                        iconSize: 18,
                        onTap: () => update(() => _endDate = null),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          );
        },
      );
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final state = context.read<AppState>();
    final amount = double.tryParse(_amountController.text.replaceAll(',', '').trim());
    if (amount == null || amount <= 0) {
      Haptics.error();
      showMoneeSnack(context, 'Enter an amount greater than zero', error: true);
      return;
    }
    final account = state.accountById(_accountId);
    if (account == null) {
      Haptics.error();
      showMoneeSnack(context, 'Choose an account first', error: true);
      return;
    }
    if (_type == TxType.transfer && !_editing) {
      final to = state.accountById(_toAccountId);
      if (to == null || to.id == account.id) {
        Haptics.error();
        showMoneeSnack(context, 'Choose two different accounts for a transfer', error: true);
        return;
      }
    }

    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final messengerContext = navigator.context;
    try {
      final note = _noteController.text.trim();
      if (_type == TxType.transfer && !_editing) {
        await state.addTransfer(
          fromId: account.id,
          toId: _toAccountId!,
          amount: amount,
          date: _date,
          note: note,
        );
        Haptics.success();
        navigator.pop();
        showMoneeSnack(messengerContext, 'Transfer recorded');
        return;
      }

      final existing = _editing ? state.txById(widget.txId) : null;
      final id = existing?.id ?? state.newId();
      String? photo = _photoPath;
      if (photo != null && photo != _originalPhotoPath) {
        try {
          photo = await state.persistPhoto(photo, id);
        } catch (_) {
          photo = _photoPath;
        }
      }
      if (photo != null && photo.isEmpty) photo = null;

      final positive = _type == TxType.income || _type == TxType.debt || (_type == TxType.transfer && (existing?.amount ?? -1) >= 0);
      final signedAmount = positive ? amount : -amount;
      final categoryId = _type == TxType.transfer ? kTransferCategory : _categoryId;
      var recurrence = _type == TxType.transfer ? Recurrence.none : _recurrence;
      if ((_type == TxType.subscription || _type == TxType.repetitive) && recurrence == Recurrence.none) {
        recurrence = Recurrence.monthly;
      }
      var title = _titleController.text.trim();
      if (title.isEmpty) {
        final categoryLabel = state.categoryById(categoryId)?.name;
        title = (categoryLabel != null && categoryLabel != 'Uncategorized') ? categoryLabel : _type.label;
      }
      final now = DateTime.now();
      final interval = _interval.clamp(1, 365);
      final tx = Tx(
        id: id,
        title: title,
        amount: signedAmount,
        categoryId: categoryId,
        accountId: account.id,
        note: note,
        date: _date,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
        isPaid: _isPaid,
        type: _type,
        recurrence: recurrence,
        interval: interval,
        endDate: recurrence == Recurrence.none ? null : _endDate,
        photoPath: photo,
        goalId: existing?.goalId,
        goalContribution: existing?.goalContribution ?? false,
        linkedId: existing?.linkedId,
        excludeFromBudget: _excludeFromBudget,
      );
      await state.saveTransaction(tx);
      Haptics.success();
      navigator.pop();
      showMoneeSnack(messengerContext, _editing ? 'Transaction updated' : 'Transaction saved');
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        Haptics.error();
        showMoneeSnack(context, 'Something went wrong while saving', error: true);
      }
    }
  }

  double? get _amountValue {
    final raw = _amountController.text.replaceAll(',', '').trim();
    final parsed = double.tryParse(raw);
    return parsed != null && parsed > 0 ? parsed : null;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final account = state.accountById(_accountId);
    final currency = account?.currency ?? state.settings.baseCurrency;
    final categories = _pickerCategories(state, _type);
    final isTransfer = _type == TxType.transfer;
    final selectedCategory = state.categoryById(_categoryId);
    final toAccount = state.accountById(_toAccountId);
    final showRepeat = _type == TxType.expense ||
        _type == TxType.income ||
        _type == TxType.upcoming ||
        _type == TxType.subscription ||
        _type == TxType.repetitive;
    final showPaid = (_type != TxType.expense && _type != TxType.income && _type != TxType.transfer) || _editing;
    final showBudgetExclusion = _type == TxType.expense ||
        _type == TxType.upcoming ||
        _type == TxType.subscription ||
        _type == TxType.repetitive;
    final positive = _type == TxType.income || _type == TxType.debt;
    final repeatValue = _recurrence == Recurrence.none
        ? 'One time'
        : '${_interval == 1 ? _recurrence.label : 'Every $_interval ${_intervalUnit(_recurrence, _interval)}'}${_endDate == null ? '' : ' · until ${state.formatDate(_endDate!)}'}';
    final bg = context.isDark ? MoneeColors.bgDark : MoneeColors.bgLight;
    final canSave = _amountValue != null &&
        account != null &&
        (!isTransfer || _editing || (toAccount != null && toAccount.id != account.id));

    return RecedeOnPush(
      child: AmbientScaffold(
        bottomNavigationBar: Container(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 12 + context.bottomInset),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                bg.withValues(alpha: 0.0),
                bg.withValues(alpha: 0.94),
              ],
            ),
          ),
          child: GradientButton(
            label: _editing ? 'Save changes' : 'Save transaction',
            icon: Icons.check_rounded,
            loading: _saving,
            onPressed: canSave ? _save : null,
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 28),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _editing ? 'Edit transaction' : 'New transaction',
                              style: context.texts.headlineSmall?.copyWith(
                                fontFamily: 'Sora',
                                fontSize: 24,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _editing
                                  ? 'Adjust the entry and save your changes.'
                                  : 'Jot it down — you can add more detail anytime.',
                              style: context.texts.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      GlassIconButton(
                        icon: Icons.close_rounded,
                        tooltip: 'Close',
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                    ],
                  ),
                ),

                if (!_editing && state.settings.scanPayEnabled) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Material(
                      color: context.softSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: context.cardBorder,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const Key('editor-scan-pay'),
                        onTap: _scanAndPay,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: MoneeColors.mint.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.qr_code_scanner_rounded, size: 21, color: MoneeColors.mintDeep),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Scan & pay', style: context.texts.titleSmall),
                                    const SizedBox(height: 1),
                                    Text(
                                      'Pay a UPI QR in your UPI app and record it here',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(Icons.chevron_right_rounded, color: context.colors.onSurfaceVariant),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],

                if (!_editing && state.templates.isNotEmpty) ...[
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      itemCount: state.templates.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final template = state.templates[index];
                        return ChoicePill(
                          label: template.name,
                          icon: iconFor(template.icon),
                          onTap: () => _applyTemplate(template),
                          selected: false,
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // The amount is the one thing every entry needs, so it gets the
                // ink card. The type switch lives inside it so the top of the
                // sheet reads as a single, calm decision.
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
                  decoration: BoxDecoration(
                    color: MoneeColors.heroInk,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            'AMOUNT',
                            style: context.texts.labelSmall?.copyWith(
                              color: MoneeColors.heroInkText.withValues(alpha: 0.52),
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const Spacer(),
                          if (account != null)
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 176),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(Radii.pill),
                                ),
                                child: Text(
                                  '${account.name} · ${account.currency}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.texts.labelSmall?.copyWith(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: MoneeColors.heroInkText.withValues(alpha: 0.72),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              currencySymbol(currency),
                              style: context.texts.headlineMedium?.copyWith(
                                fontFamily: 'Sora',
                                fontSize: 26,
                                fontWeight: FontWeight.w500,
                                color: MoneeColors.heroInkText.withValues(alpha: 0.55),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _amountController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                              ],
                              cursorColor: MoneeColors.mint,
                              onChanged: (_) => setState(() {}),
                              style: context.texts.displaySmall?.copyWith(
                                fontFamily: 'Sora',
                                fontSize: 42,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.8,
                                color: positive ? MoneeColors.mint : MoneeColors.heroInkText,
                              ),
                              decoration: InputDecoration(
                                hintText: '0.00',
                                hintStyle: context.texts.displaySmall?.copyWith(
                                  fontFamily: 'Sora',
                                  fontSize: 42,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.8,
                                  color: MoneeColors.heroInkText.withValues(alpha: 0.22),
                                ),
                                filled: false,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _TypeBar(
                        type: _type,
                        primary: _primaryTypes,
                        onPrimary: _onTypeChanged,
                        onMore: _openTypeSheet,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                if (!isTransfer) ...[
                  Row(
                    children: [
                      Icon(Icons.category_rounded, size: 16, color: context.colors.onSurfaceVariant),
                      const SizedBox(width: 8),
                      Text(
                        'Category',
                        style: context.texts.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                      ),
                      const Spacer(),
                      if (selectedCategory != null)
                        Text(
                          selectedCategory.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.texts.labelMedium?.copyWith(
                            color: context.colors.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 68,
                    child: categories.isEmpty
                        ? Align(
                            alignment: Alignment.centerLeft,
                            child: Text('No categories yet. Add one to get started.', style: context.texts.bodySmall),
                          )
                        : ListView.separated(
                            scrollDirection: Axis.horizontal,
                            clipBehavior: Clip.none,
                            itemCount: categories.length + 1,
                            separatorBuilder: (_, __) => const SizedBox(width: 10),
                            itemBuilder: (context, index) {
                              if (index == categories.length) {
                                return _CategoryChip(
                                  label: 'Manage',
                                  icon: Icons.tune_rounded,
                                  color: context.colors.onSurfaceVariant,
                                  selected: false,
                                  onTap: () {
                                    Navigator.of(context).push(
                                      RecedePageRoute<void>(builder: (_) => const CategoriesScreen()),
                                    );
                                  },
                                );
                              }
                              final category = categories[index];
                              return _CategoryChip(
                                label: category.name,
                                icon: iconFor(category.icon),
                                color: Color(category.color),
                                selected: category.id == _categoryId,
                                onTap: () {
                                  Haptics.tap();
                                  setState(() {
                                    _categoryId = category.id;
                                    _categoryTouched = true;
                                  });
                                },
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Everything optional lives in one quiet ledger card.
                GlassCard(
                  radius: 24,
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _InlineInput(
                        controller: _titleController,
                        hint: 'Title',
                        icon: Icons.title_rounded,
                        textInputAction: TextInputAction.next,
                        onChanged: (value) {
                          _onTitleChanged(value);
                          setState(() {});
                        },
                        suffix: _titleController.text.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () => setState(_titleController.clear),
                                icon: Icon(Icons.close_rounded, size: 17, color: context.colors.onSurfaceVariant),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                              ),
                      ),
                      _Hairline(),

                      _DetailRow(
                        icon: Icons.account_balance_wallet_rounded,
                        label: isTransfer && !_editing ? 'From account' : 'Account',
                        value: account == null ? 'Choose account' : '${account.name} · ${account.currency}',
                        onTap: () => _openAccountSheet(to: false),
                      ),

                      if (isTransfer && !_editing) ...[
                        _Hairline(),
                        _DetailRow(
                          icon: Icons.swap_horiz_rounded,
                          label: 'To account',
                          value: toAccount == null ? 'Choose account' : '${toAccount.name} · ${toAccount.currency}',
                          onTap: () => _openAccountSheet(to: true),
                        ),
                      ],

                      _Hairline(),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: _TapField(
                                icon: Icons.event_rounded,
                                label: state.formatDate(_date),
                                onTap: _pickDate,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: _TapField(
                                icon: Icons.schedule_rounded,
                                label: state.formatTime(_date),
                                onTap: _pickTime,
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (showRepeat) ...[
                        _Hairline(),
                        _DetailRow(
                          icon: Icons.event_repeat_rounded,
                          label: 'Repeat',
                          value: repeatValue,
                          onTap: _openRepeatSheet,
                        ),
                      ],

                      if (showPaid) ...[
                        _Hairline(),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              Icon(
                                _isPaid ? Icons.check_circle_outline_rounded : Icons.schedule_rounded,
                                size: 18,
                                color: context.colors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _isPaid ? 'Paid' : 'Pending',
                                  style: context.texts.labelMedium?.copyWith(
                                    color: context.colors.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Switch(
                                value: _isPaid,
                                onChanged: (value) {
                                  Haptics.tap();
                                  setState(() => _isPaid = value);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],

                      if (showBudgetExclusion) ...[
                        _Hairline(),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              Icon(
                                Icons.filter_alt_off_rounded,
                                size: 18,
                                color: context.colors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Exclude from budgets',
                                      style: context.texts.labelMedium?.copyWith(
                                        color: context.colors.onSurface,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      'Keeps this entry out of budget spending and safe to spend',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: _excludeFromBudget,
                                onChanged: (value) {
                                  Haptics.tap();
                                  setState(() => _excludeFromBudget = value);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],

                      _Hairline(),
                      _InlineInput(
                        controller: _noteController,
                        hint: 'Note (optional)',
                        icon: Icons.notes_rounded,
                        maxLines: 2,
                      ),
                      _Hairline(),
                      _ReceiptRow(
                        photoPath: _photoPath,
                        onPick: _pickImage,
                        onRemove: () => setState(() => _photoPath = null),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TypeBar extends StatelessWidget {
  final TxType type;
  final List<TxType> primary;
  final ValueChanged<TxType> onPrimary;
  final VoidCallback onMore;

  const _TypeBar({
    required this.type,
    required this.primary,
    required this.onPrimary,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    final isMore = !primary.contains(type);
    final entries = <({String label, bool selected, VoidCallback onTap})>[
      for (final item in primary)
        (label: item.label, selected: type == item, onTap: () => onPrimary(item)),
      (
        label: isMore ? type.label : 'More',
        selected: isMore,
        onTap: onMore,
      ),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          for (final entry in entries)
            Expanded(
              child: Semantics(
                button: true,
                selected: entry.selected,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: entry.onTap,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                    decoration: BoxDecoration(
                      color: entry.selected ? MoneeColors.heroInkText : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          entry.label,
                          maxLines: 1,
                          style: context.texts.labelMedium?.copyWith(
                            fontSize: 12,
                            fontWeight: entry.selected ? FontWeight.w700 : FontWeight.w500,
                            color: entry.selected
                                ? MoneeColors.heroInk
                                : MoneeColors.heroInkText.withValues(alpha: 0.68),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Hairline extends StatelessWidget {
  const _Hairline();

  @override
  Widget build(BuildContext context) {
    return Container(height: 1, color: context.hairline);
  }
}

class _InlineInput extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;
  final int maxLines;
  final Widget? suffix;

  const _InlineInput({
    required this.controller,
    required this.hint,
    required this.icon,
    this.onChanged,
    this.textInputAction,
    this.maxLines = 1,
    this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: context.colors.onSurfaceVariant),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            textInputAction: textInputAction,
            maxLines: maxLines,
            textCapitalization: TextCapitalization.sentences,
            style: context.texts.bodyLarge?.copyWith(fontSize: 15),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: context.texts.bodyLarge?.copyWith(
                fontSize: 15,
                color: context.colors.onSurfaceVariant.withValues(alpha: 0.7),
              ),
              filled: false,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 13),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
          ),
        ),
        if (suffix != null) suffix!,
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.sm),
        onTap: () {
          Haptics.tap();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 2),
          child: Row(
            children: [
              Icon(icon, size: 18, color: context.colors.onSurfaceVariant),
              const SizedBox(width: 12),
              Text(label, style: context.texts.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: context.texts.labelMedium?.copyWith(
                    color: context.colors.onSurface,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded, size: 18, color: context.colors.onSurfaceVariant.withValues(alpha: 0.7)),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 64,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: selected ? color : color.withValues(alpha: context.isDark ? 0.14 : 0.11),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected ? color : color.withValues(alpha: 0.10),
                    width: 1,
                  ),
                ),
                child: Icon(icon, size: 20, color: selected ? Colors.white : color),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: context.texts.labelSmall?.copyWith(
                  fontSize: 10.5,
                  height: 1.15,
                  letterSpacing: 0,
                  color: selected ? context.colors.onSurface : context.colors.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  final String? photoPath;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  const _ReceiptRow({
    required this.photoPath,
    required this.onPick,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(Radii.sm),
                onTap: () {
                  Haptics.tap();
                  onPick();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
                  child: Row(
                    children: [
                      if (photoPath == null)
                        Icon(Icons.receipt_long_rounded, size: 18, color: context.colors.onSurfaceVariant)
                      else
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.file(
                            File(photoPath!),
                            width: 26,
                            height: 26,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.broken_image_rounded,
                              size: 18,
                              color: context.colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          photoPath == null ? 'Add receipt photo' : 'Receipt photo attached',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.texts.labelMedium?.copyWith(
                            color: context.colors.onSurface,
                            fontWeight: FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Icon(
                        photoPath == null ? Icons.chevron_right_rounded : Icons.swap_horiz_rounded,
                        size: 18,
                        color: context.colors.onSurfaceVariant.withValues(alpha: 0.7),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (photoPath != null)
            IconButton(
              tooltip: 'Remove photo',
              onPressed: () {
                Haptics.tap();
                onRemove();
              },
              icon: Icon(Icons.close_rounded, size: 17, color: context.colors.onSurfaceVariant),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            ),
        ],
      ),
    );
  }
}

class _SheetOption extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _SheetOption({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? color.withValues(alpha: context.isDark ? 0.16 : 0.09) : context.softSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        side: BorderSide(color: selected ? color.withValues(alpha: 0.45) : context.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Haptics.tap();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: context.texts.titleSmall?.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: context.texts.bodySmall?.copyWith(fontSize: 11.5)),
                  ],
                ),
              ),
              if (selected)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Icon(Icons.check_circle_rounded, size: 19, color: color),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TapField extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _TapField({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(Radii.sm),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.sm),
        onTap: () {
          Haptics.tap();
          onTap();
        },
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: context.mutedSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.hairline),
          ),
          child: Row(
            children: [
              Icon(icon, size: 16, color: context.colors.onSurfaceVariant),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.texts.labelMedium?.copyWith(
                    color: context.colors.onSurface,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepperValue extends StatelessWidget {
  final int value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  const _StepperValue({required this.value, this.onMinus, this.onPlus});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlassIconButton(icon: Icons.remove_rounded, size: 34, iconSize: 17, onTap: onMinus),
        SizedBox(
          width: 38,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: context.texts.titleMedium,
          ),
        ),
        GlassIconButton(icon: Icons.add_rounded, size: 34, iconSize: 17, onTap: onPlus),
      ],
    );
  }
}
