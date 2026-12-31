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

class TransactionEditorScreen extends StatefulWidget {
  final String? txId;
  const TransactionEditorScreen({super.key, this.txId});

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
  bool _categoryTouched = false;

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
        return state.categories.where((c) => !c.isIncome && c.id != kTransferCategory).toList();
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

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 82,
      );
      if (picked == null || !mounted) return;
      setState(() => _photoPath = picked.path);
      Haptics.tap();
    } catch (_) {
      if (mounted) showMoneeSnack(context, 'Could not open the photo picker', error: true);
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

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final account = state.accountById(_accountId);
    final currency = account?.currency ?? state.settings.baseCurrency;
    final categories = _pickerCategories(state, _type);
    final isTransfer = _type == TxType.transfer;
    final showRecurrence = _type == TxType.upcoming || _type == TxType.subscription || _type == TxType.repetitive;
    final showPaidToggle = _type != TxType.expense && _type != TxType.income && _type != TxType.transfer || _editing;
    final canChooseCategory = categories.any((c) => c.id == _categoryId) || isTransfer;

    return AmbientScaffold(
      appBar: AppBar(
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(
            child: GlassIconButton(
              icon: Icons.close_rounded,
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
        title: Text(_editing ? 'Edit transaction' : 'New transaction', style: context.texts.titleLarge),
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(20, 10, 20, 12 + context.bottomInset),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              (context.isDark ? MoneeColors.bgDark : MoneeColors.bgLight).withValues(alpha: 0.0),
              (context.isDark ? MoneeColors.bgDark : MoneeColors.bgLight).withValues(alpha: 0.92),
            ],
          ),
        ),
        child: GradientButton(
          label: _editing ? 'Save changes' : 'Save transaction',
          icon: Icons.check_rounded,
          loading: _saving,
          onPressed: _save,
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_editing && state.templates.isNotEmpty) ...[
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: state.templates.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final template = state.templates[index];
                    return ChoicePill(
                      label: template.name,
                      icon: iconFor(template.icon),
                      onTap: () => _applyTemplate(template),
                      selected: false,
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],
            // Amount
            GlassCard(
              radius: 26,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: Column(
                children: [
                  Text('AMOUNT', style: context.texts.labelSmall?.copyWith(letterSpacing: 1.0)),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        currencySymbol(currency),
                        style: context.texts.headlineMedium?.copyWith(
                          fontFamily: 'Sora',
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _amountController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          textAlign: TextAlign.left,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                          ],
                          style: context.texts.displaySmall?.copyWith(
                            fontFamily: 'Sora',
                            fontSize: 38,
                            fontWeight: FontWeight.w700,
                            color: _type == TxType.income || _type == TxType.debt ? MoneeColors.mintDeep : context.colors.onSurface,
                          ),
                          decoration: InputDecoration(
                            hintText: '0.00',
                            hintStyle: context.texts.displaySmall?.copyWith(
                              fontFamily: 'Sora',
                              fontSize: 38,
                              fontWeight: FontWeight.w700,
                              color: context.colors.onSurfaceVariant.withValues(alpha: 0.35),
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
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: _typeColor(_type).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(Radii.pill),
                        ),
                        child: Text(
                          _type.label,
                          style: context.texts.labelSmall?.copyWith(color: _typeColor(_type)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Type
            _EditorCard(
              title: 'Type',
              icon: Icons.swap_vert_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final type in TxType.values)
                        ChoicePill(
                          label: type.label,
                          icon: _typeIcon(type),
                          color: _typeColor(type),
                          selected: _type == type,
                          onTap: () => _onTypeChanged(type),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline_rounded, size: 15, color: context.colors.onSurfaceVariant),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(_typeHint(_type), style: context.texts.bodySmall?.copyWith(fontSize: 12)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Account(s)
            _EditorCard(
              title: _type == TxType.transfer && !_editing ? 'From account' : 'Account',
              icon: Icons.account_balance_wallet_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final a in state.accounts.where((a) => !a.archived))
                        ChoicePill(
                          label: '${a.name} · ${a.currency}',
                          icon: iconFor(a.icon),
                          color: Color(a.color),
                          selected: a.id == _accountId,
                          onTap: () => setState(() {
                            _accountId = a.id;
                            if (_toAccountId == a.id) {
                              final other = state.accounts.where((x) => x.id != a.id).toList();
                              _toAccountId = other.isNotEmpty ? other.first.id : null;
                            }
                          }),
                        ),
                    ],
                  ),
                  if (_type == TxType.transfer && !_editing) ...[
                    const SizedBox(height: 16),
                    Text('TO ACCOUNT', style: context.texts.labelSmall?.copyWith(letterSpacing: 0.8)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final a in state.accounts.where((a) => !a.archived && a.id != _accountId))
                          ChoicePill(
                            label: '${a.name} · ${a.currency}',
                            icon: iconFor(a.icon),
                            color: Color(a.color),
                            selected: a.id == _toAccountId,
                            onTap: () => setState(() => _toAccountId = a.id),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'The converted amount is calculated automatically using your saved exchange rates.',
                      style: context.texts.bodySmall?.copyWith(fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),

            // Category
            if (!isTransfer) ...[
              const SizedBox(height: 16),
              _EditorCard(
                title: 'Category',
                icon: Icons.category_rounded,
                child: categories.isEmpty
                    ? Text('No categories yet. Add one to get started.', style: context.texts.bodySmall)
                    : SizedBox(
                        height: 92,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          itemCount: categories.length + 1,
                          separatorBuilder: (_, __) => const SizedBox(width: 10),
                          itemBuilder: (context, index) {
                            if (index == categories.length) {
                              return _CategoryPickItem(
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
                            final selected = category.id == _categoryId;
                            return _CategoryPickItem(
                              label: category.name,
                              icon: iconFor(category.icon),
                              color: Color(category.color),
                              selected: selected,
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
              ),
            ],

            // Title & note
            const SizedBox(height: 16),
            _EditorCard(
              title: 'Details',
              icon: Icons.edit_note_rounded,
              child: Column(
                children: [
                  MoneeTextField(
                    controller: _titleController,
                    label: 'Title',
                    hint: 'e.g. Coffee with Alex',
                    icon: Icons.title_rounded,
                    textInputAction: TextInputAction.next,
                    onChanged: _onTitleChanged,
                    suffix: _titleController.text.isNotEmpty
                        ? IconButton(
                            onPressed: () => setState(() => _titleController.clear()),
                            icon: const Icon(Icons.close_rounded, size: 18),
                          )
                        : null,
                  ),
                  const SizedBox(height: 12),
                  MoneeTextField(
                    controller: _noteController,
                    label: 'Note',
                    hint: 'Add a little context…',
                    icon: Icons.notes_rounded,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (_type != TxType.credit && _type != TxType.debt)
                        Expanded(child: _CategoryHint(categoryId: _categoryId, visible: !isTransfer && canChooseCategory))
                      else
                        const Spacer(),
                    ],
                  ),
                ],
              ),
            ),

            // Date & time
            const SizedBox(height: 16),
            _EditorCard(
              title: 'Date & time',
              icon: Icons.calendar_today_rounded,
              child: Row(
                children: [
                  Expanded(
                    child: _TapField(
                      icon: Icons.event_rounded,
                      label: state.formatDate(_date),
                      onTap: _pickDate,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _TapField(
                      icon: Icons.schedule_rounded,
                      label: state.formatTime(_date),
                      onTap: _pickTime,
                    ),
                  ),
                ],
              ),
            ),

            // Recurrence
            if (showRecurrence || _type == TxType.expense || _type == TxType.income) ...[
              const SizedBox(height: 16),
              _EditorCard(
                title: showRecurrence ? 'Schedule' : 'Repeat',
                icon: Icons.event_repeat_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final r in Recurrence.values)
                          ChoicePill(
                            label: r == Recurrence.none ? 'One time' : r.label,
                            selected: _recurrence == r,
                            onTap: () => setState(() {
                              _recurrence = r;
                              if (r == Recurrence.none) _endDate = null;
                            }),
                          ),
                      ],
                    ),
                    if (_recurrence != Recurrence.none) ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Text('Repeat every', style: context.texts.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
                          const Spacer(),
                          _StepperValue(
                            value: _interval,
                            onMinus: _interval > 1 ? () => setState(() => _interval--) : null,
                            onPlus: _interval < 365 ? () => setState(() => _interval++) : null,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _recurrence == Recurrence.daily
                                ? (_interval == 1 ? 'day' : 'days')
                                : _recurrence == Recurrence.weekly
                                    ? (_interval == 1 ? 'week' : 'weeks')
                                    : _recurrence == Recurrence.monthly
                                        ? (_interval == 1 ? 'month' : 'months')
                                        : (_interval == 1 ? 'year' : 'years'),
                            style: context.texts.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _TapField(
                              icon: Icons.event_busy_rounded,
                              label: _endDate == null ? 'No end date' : 'Until ${state.formatDate(_endDate!)}',
                              onTap: _pickEndDate,
                            ),
                          ),
                          if (_endDate != null) ...[
                            const SizedBox(width: 8),
                            GlassIconButton(
                              icon: Icons.close_rounded,
                              size: 40,
                              iconSize: 18,
                              onTap: () => setState(() => _endDate = null),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],

            // Paid switch
            if (showPaidToggle) ...[
              const SizedBox(height: 16),
              GlassCard(
                radius: 22,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: (_isPaid ? MoneeColors.mint : MoneeColors.amber).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        _isPaid ? Icons.check_circle_rounded : Icons.schedule_rounded,
                        size: 21,
                        color: _isPaid ? MoneeColors.mintDeep : MoneeColors.amber,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_isPaid ? 'Paid / settled' : 'Unpaid / pending', style: context.texts.titleSmall),
                          const SizedBox(height: 2),
                          Text(
                            _isPaid ? 'Counts toward your balances and budgets.' : 'Stays on your upcoming list until marked paid.',
                            style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                          ),
                        ],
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

            // Receipt photo
            const SizedBox(height: 16),
            _EditorCard(
              title: 'Receipt photo',
              icon: Icons.photo_camera_rounded,
              trailing: _photoPath != null
                  ? TextButton.icon(
                      onPressed: () => setState(() => _photoPath = null),
                      icon: const Icon(Icons.delete_outline_rounded, size: 17),
                      label: const Text('Remove'),
                      style: TextButton.styleFrom(foregroundColor: MoneeColors.coral),
                    )
                  : null,
              child: _photoPath == null
                  ? SoftButton(
                      label: 'Attach a photo',
                      icon: Icons.add_photo_alternate_rounded,
                      onPressed: _pickImage,
                    )
                  : Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.file(
                            File(_photoPath!),
                            width: 86,
                            height: 86,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              width: 86,
                              height: 86,
                              color: context.softSurface,
                              child: const Icon(Icons.broken_image_rounded),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Photo attached', style: context.texts.titleSmall),
                              const SizedBox(height: 2),
                              Text(
                                'It will morph into the detail view when you open this transaction.',
                                style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        GlassIconButton(icon: Icons.swap_horiz_rounded, size: 40, onTap: _pickImage),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditorCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  const _EditorCard({required this.title, required this.icon, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: context.colors.onSurfaceVariant),
              const SizedBox(width: 8),
              Text(title.toUpperCase(), style: context.texts.labelSmall?.copyWith(letterSpacing: 0.9)),
              const Spacer(),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _CategoryPickItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryPickItem({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 68,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: color.withValues(alpha: selected ? 0.28 : (context.isDark ? 0.14 : 0.12)),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: selected ? color : color.withValues(alpha: 0.22),
                  width: selected ? 2 : 1,
                ),
                boxShadow: selected
                    ? [BoxShadow(color: color.withValues(alpha: 0.32), blurRadius: 14, offset: const Offset(0, 5))]
                    : null,
              ),
              child: Icon(icon, size: 24, color: color),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: context.texts.labelSmall?.copyWith(
                fontSize: 10.5,
                height: 1.2,
                color: selected ? context.colors.onSurface : context.colors.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryHint extends StatelessWidget {
  final String categoryId;
  final bool visible;
  const _CategoryHint({required this.categoryId, required this.visible});

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    final state = context.watch<AppState>();
    final name = state.categoryName(categoryId);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, size: 13, color: MoneeColors.amber),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Categorised as $name · type a title and Monee suggests a category automatically',
              style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
            ),
          ),
        ],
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
