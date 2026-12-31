import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../theme/ambient_background.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

class AutomationScreen extends StatefulWidget {
  const AutomationScreen({super.key});

  @override
  State<AutomationScreen> createState() => _AutomationScreenState();
}

class _AutomationScreenState extends State<AutomationScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _tabs.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AmbientScaffold(
      appBar: AppBar(
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(child: GlassIconButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop())),
        ),
        title: Text('Automation', style: context.texts.titleLarge),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: GlassIconButton(icon: Icons.add_rounded, tooltip: 'Add', onTap: () => _openCreate(context)),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: GlassCard(
              radius: 18,
              padding: const EdgeInsets.all(4),
              child: TabBar(
                controller: _tabs,
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  gradient: MoneeColors.primaryGradient(context.colors.primary.toARGB32()),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [BoxShadow(color: context.colors.primary.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4))],
                ),
                labelColor: Colors.white,
                unselectedLabelColor: context.colors.onSurfaceVariant,
                labelStyle: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 13),
                unselectedLabelStyle: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w600, fontSize: 13),
                tabs: const [
                  Tab(height: 40, text: 'Smart titles'),
                  Tab(height: 40, text: 'Templates'),
                  Tab(height: 40, text: 'Message parser'),
                ],
              ),
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [
          _SmartTitlesPane(),
          _TemplatesPane(),
          _ParserPane(),
        ],
      ),
    );
  }

  Future<void> _openCreate(BuildContext context) async {
    Haptics.tap();
    switch (_tabs.index) {
      case 0:
        await _showSmartTitleEditor(context, null);
      case 1:
        await _showTemplateEditor(context, null);
      case 2:
        await _showScannerEditor(context, null);
    }
  }
}

// -----------------------------------------------------------------------------
// Smart titles
// -----------------------------------------------------------------------------

Future<void> _showSmartTitleEditor(BuildContext context, SmartTitle? rule) async {
  final state = context.read<AppState>();
  final controller = TextEditingController(text: rule?.title ?? '');
  String? categoryId = rule?.categoryId ?? (state.categories.isNotEmpty ? state.categories.first.id : null);
  var exact = rule?.exactMatch ?? false;
  await showGlassSheet<void>(context, (sheetContext) {
    return StatefulBuilder(
      builder: (context, setSheetState) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(
              title: rule == null ? 'New smart title' : 'Edit smart title',
              subtitle: 'When a transaction title matches, Monee picks this category automatically.',
            ),
            MoneeTextField(
              controller: controller,
              label: 'Title contains',
              hint: 'e.g. Starbucks',
              icon: Icons.auto_awesome_rounded,
              autofocus: rule == null,
            ),
            const SizedBox(height: 6),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text('Exact match only', style: context.texts.titleSmall),
              subtitle: Text('Off means any title containing the text matches', style: context.texts.bodySmall),
              value: exact,
              onChanged: (value) => setSheetState(() => exact = value),
            ),
            const FormSectionLabel('Category'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in state.categories.where((c) => c.id != kTransferCategory))
                  ChoicePill(
                    label: c.name,
                    icon: iconFor(c.icon),
                    color: Color(c.color),
                    selected: categoryId == c.id,
                    onTap: () => setSheetState(() => categoryId = c.id),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            GradientButton(
              label: rule == null ? 'Add rule' : 'Save rule',
              icon: Icons.check_rounded,
              onPressed: () async {
                final text = controller.text.trim();
                if (text.isEmpty || categoryId == null) {
                  Haptics.error();
                  showMoneeSnack(sheetContext, 'Enter the matching text and pick a category', error: true);
                  return;
                }
                await state.saveSmartTitle(
                  SmartTitle(
                    id: rule?.id ?? state.newId(),
                    title: text,
                    categoryId: categoryId!,
                    exactMatch: exact,
                    createdAt: rule?.createdAt ?? DateTime.now(),
                  ),
                );
                if (sheetContext.mounted) Navigator.pop(sheetContext);
                if (context.mounted) {
                  Haptics.success();
                  showMoneeSnack(context, 'Smart title saved');
                }
              },
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  });
  controller.dispose();
}

class _SmartTitlesPane extends StatelessWidget {
  const _SmartTitlesPane();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final rules = state.smartTitles;
    return ListView(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 40 + context.bottomInset),
      children: [
        GlassCard(
          radius: 22,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: MoneeColors.amber.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.auto_awesome_rounded, color: MoneeColors.amber, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Smart titles learn your habits: type a title in the transaction editor and Monee picks the right category instantly.',
                  style: context.texts.bodySmall?.copyWith(fontSize: 12, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (rules.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 40),
            child: EmptyState(
              icon: Icons.auto_awesome_rounded,
              title: 'No smart rules yet',
              message: 'Add a rule like “Starbucks → Coffee” and future transactions categorise themselves.',
              actionLabel: 'Add smart title',
              onAction: () => _showSmartTitleEditor(context, null),
            ),
          )
        else
          for (final rule in rules) ...[
            GlassCard(
              radius: 22,
              padding: const EdgeInsets.all(14),
              onTap: () => _showSmartTitleEditor(context, rule),
              child: Row(
                children: [
                  CategoryAvatar(categoryId: rule.categoryId, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('“${rule.title}”', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.texts.titleSmall),
                        const SizedBox(height: 3),
                        Text(
                          '${rule.exactMatch ? 'Exact match' : 'Contains'} → ${state.categoryName(rule.categoryId)}',
                          style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () async {
                      Haptics.tap();
                      await state.deleteSmartTitle(rule.id);
                      if (context.mounted) showMoneeSnack(context, 'Smart title removed');
                    },
                    icon: Icon(Icons.delete_outline_rounded, size: 20, color: MoneeColors.coral),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Templates
// -----------------------------------------------------------------------------

Future<void> _showTemplateEditor(BuildContext context, TxTemplate? template) async {
  final state = context.read<AppState>();
  final nameController = TextEditingController(text: template?.name ?? '');
  final titleController = TextEditingController(text: template?.title ?? '');
  final amountController = TextEditingController(
    text: template == null ? '' : (template.amount == template.amount.roundToDouble() ? template.amount.toStringAsFixed(0) : template.amount.toStringAsFixed(2)),
  );
  final noteController = TextEditingController(text: template?.note ?? '');
  var type = template?.type == TxType.income ? TxType.income : TxType.expense;
  var categoryId = template?.categoryId ?? (state.categories.isNotEmpty ? state.categories.first.id : '');
  var accountId = template?.accountId ?? (state.accounts.isNotEmpty ? state.accounts.first.id : '');
  var icon = template?.icon ?? 'bolt';

  await showGlassSheet<void>(context, (sheetContext) {
    return StatefulBuilder(
      builder: (context, setSheetState) {
        final cats = state.categories.where((c) => c.isIncome == (type == TxType.income) && c.id != kTransferCategory).toList();
        if (cats.isNotEmpty && !cats.any((c) => c.id == categoryId)) categoryId = cats.first.id;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(
              title: template == null ? 'New template' : 'Edit template',
              subtitle: 'Reuse a transaction you make often with one tap.',
            ),
            MoneeTextField(controller: nameController, label: 'Template name', hint: 'e.g. Morning coffee', icon: Icons.bookmark_rounded),
            const SizedBox(height: 12),
            MoneeTextField(controller: titleController, label: 'Transaction title', hint: 'e.g. Flat white', icon: Icons.title_rounded),
            const SizedBox(height: 12),
            MoneeTextField(
              controller: amountController,
              label: 'Amount',
              hint: '0.00',
              icon: Icons.attach_money_rounded,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            const FormSectionLabel('Type'),
            Wrap(
              spacing: 8,
              children: [
                for (final t in const [TxType.expense, TxType.income])
                  ChoicePill(
                    label: t.label,
                    icon: t == TxType.income ? Icons.south_west_rounded : Icons.north_east_rounded,
                    color: t == TxType.income ? MoneeColors.mintDeep : MoneeColors.coral,
                    selected: type == t,
                    onTap: () => setSheetState(() => type = t),
                  ),
              ],
            ),
            const FormSectionLabel('Account'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in state.accounts.where((a) => !a.archived))
                  ChoicePill(
                    label: a.name,
                    icon: iconFor(a.icon),
                    color: Color(a.color),
                    selected: accountId == a.id,
                    onTap: () => setSheetState(() => accountId = a.id),
                  ),
              ],
            ),
            const FormSectionLabel('Category'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in cats)
                  ChoicePill(
                    label: c.name,
                    icon: iconFor(c.icon),
                    color: Color(c.color),
                    selected: categoryId == c.id,
                    onTap: () => setSheetState(() => categoryId = c.id),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            MoneeTextField(controller: noteController, label: 'Note (optional)', hint: 'e.g. Oat milk', icon: Icons.notes_rounded),
            const FormSectionLabel('Icon'),
            IconPickerGrid(selected: icon, onSelected: (value) => setSheetState(() => icon = value)),
            const SizedBox(height: 16),
            GradientButton(
              label: template == null ? 'Add template' : 'Save template',
              icon: Icons.check_rounded,
              onPressed: () async {
                final name = nameController.text.trim();
                final amount = double.tryParse(amountController.text.replaceAll(',', '').trim());
                if (name.isEmpty || amount == null || amount <= 0 || accountId.isEmpty) {
                  Haptics.error();
                  showMoneeSnack(sheetContext, 'Name, amount and an account are required', error: true);
                  return;
                }
                await state.saveTemplate(
                  TxTemplate(
                    id: template?.id ?? state.newId(),
                    name: name,
                    title: titleController.text.trim().isEmpty ? name : titleController.text.trim(),
                    amount: amount,
                    categoryId: categoryId,
                    accountId: accountId,
                    type: type,
                    note: noteController.text.trim(),
                    icon: icon,
                    createdAt: template?.createdAt ?? DateTime.now(),
                  ),
                );
                if (sheetContext.mounted) Navigator.pop(sheetContext);
                if (context.mounted) {
                  Haptics.success();
                  showMoneeSnack(context, 'Template saved');
                }
              },
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  });
  nameController.dispose();
  titleController.dispose();
  amountController.dispose();
  noteController.dispose();
}

class _TemplatesPane extends StatelessWidget {
  const _TemplatesPane();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final templates = state.templates;
    return ListView(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 40 + context.bottomInset),
      children: [
        GlassCard(
          radius: 22,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: MoneeColors.sky.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.bolt_rounded, color: MoneeColors.sky, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Templates appear as quick chips in the new transaction screen. Tap one and the form fills itself — or tap “Add” here to record it instantly.',
                  style: context.texts.bodySmall?.copyWith(fontSize: 12, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (templates.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 40),
            child: EmptyState(
              icon: Icons.bookmark_rounded,
              title: 'No templates yet',
              message: 'Save your regular coffee, rent or salary as a template for one-tap entry.',
              actionLabel: 'Create template',
              onAction: () => _showTemplateEditor(context, null),
            ),
          )
        else
          for (final t in templates) ...[
            GlassCard(
              radius: 22,
              padding: const EdgeInsets.all(14),
              onTap: () => _showTemplateEditor(context, t),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: (t.type == TxType.income ? MoneeColors.mintDeep : MoneeColors.coral).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(iconFor(t.icon), size: 21, color: t.type == TxType.income ? MoneeColors.mintDeep : MoneeColors.coral),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.texts.titleSmall),
                        const SizedBox(height: 3),
                        Text(
                          '${t.type == TxType.income ? '+' : '−'}${state.money(t.amount, currency: state.accountById(t.accountId)?.currency)} · ${state.categoryName(t.categoryId)}',
                          style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Use now',
                    onPressed: () async {
                      Haptics.medium();
                      await state.addFromTemplate(t);
                      if (context.mounted) showMoneeSnack(context, '"${t.name}" added');
                    },
                    icon: Icon(Icons.play_circle_fill_rounded, size: 30, color: context.colors.primary),
                  ),
                  IconButton(
                    onPressed: () async {
                      final ok = await showConfirmDialog(
                        context,
                        title: 'Delete template?',
                        message: '"${t.name}" will be removed. Past transactions are not affected.',
                        confirmLabel: 'Delete',
                        danger: true,
                      );
                      if (ok) await state.deleteTemplate(t.id);
                    },
                    icon: Icon(Icons.delete_outline_rounded, size: 20, color: context.colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Message parser
// -----------------------------------------------------------------------------

double? _extractAmount(String message) {
  final cleaned = message.replaceAll(',', '.');
  final patterns = [
    RegExp(r'(?:rs\.?|inr|₹|\$|€|£|usd|eur|gbp|aed|sar|pkr|bdt|ngn|kes|php|idr|myr|thb|vnd|zar|egp)\s*([0-9]+(?:\.[0-9]{1,2})?)', caseSensitive: false),
    RegExp(r'([0-9]+(?:\.[0-9]{1,2})?)\s*(?:rs\.?|inr|usd|eur|gbp|aed|sar|pkr|bdt|ngn|kes|php|idr|myr|thb|vnd|zar|egp|₹|\$|€|£)', caseSensitive: false),
    RegExp(r'(?:amount|amt|debited|credited|spent|paid|received|dr|cr)[^0-9]{0,14}([0-9]+(?:\.[0-9]{1,2})?)', caseSensitive: false),
    RegExp(r'([0-9]+\.[0-9]{2})'),
  ];
  for (final p in patterns) {
    final m = p.firstMatch(message);
    if (m != null) {
      final value = double.tryParse(m.group(1)!);
      if (value != null && value > 0) return value;
    }
  }
  return null;
}

String? _extractBetween(String text, String before, String after) {
  var start = 0;
  if (before.isNotEmpty) {
    final i = text.toLowerCase().indexOf(before.toLowerCase());
    if (i < 0) return null;
    start = i + before.length;
  }
  var end = text.length;
  if (after.isNotEmpty) {
    final j = text.toLowerCase().indexOf(after.toLowerCase(), start);
    if (j >= 0) end = j;
  }
  if (end <= start) return null;
  return text.substring(start, end).trim();
}

String _fallbackTitle(String message) {
  var line = message.split(RegExp(r'[\r\n]')).first.trim();
  line = line.replaceAll(RegExp(r'(rs\.?|inr|usd|eur|gbp|aed|sar|₹|\$|€|£)\s*[0-9]+(?:\.[0-9]{1,2})?', caseSensitive: false), '').trim();
  line = line.replaceAll(RegExp(r'\s+'), ' ');
  if (line.length > 60) line = '${line.substring(0, 57)}…';
  return line.isEmpty ? 'Parsed transaction' : line;
}

class _ParserPane extends StatefulWidget {
  const _ParserPane();

  @override
  State<_ParserPane> createState() => _ParserPaneState();
}

class _ParserPaneState extends State<_ParserPane> {
  final TextEditingController _messageController = TextEditingController();
  String? _templateId;
  double? _amount;
  String _title = '';
  bool _income = false;
  String? _accountId;
  String? _categoryId;
  String _status = '';

  void _parse(AppState state, String message) {
    final text = message.trim();
    if (text.isEmpty) {
      setState(() {
        _amount = null;
        _title = '';
        _status = '';
      });
      return;
    }
    ScannerTemplate? matched;
    for (final t in state.scannerTemplates) {
      if (t.contains.trim().isNotEmpty && text.toLowerCase().contains(t.contains.trim().toLowerCase())) {
        matched = t;
        break;
      }
    }
    double? amount;
    String title = '';
    if (matched != null) {
      final rawAmount = _extractBetween(text, matched.amountBefore, matched.amountAfter);
      if (rawAmount != null) {
        final cleaned = rawAmount.replaceAll(RegExp(r'[^0-9.,]'), '').replaceAll(',', '.');
        amount = double.tryParse(cleaned);
      }
      title = _extractBetween(text, matched.titleBefore, matched.titleAfter) ?? '';
    }
    amount ??= _extractAmount(text);
    if (title.trim().isEmpty) title = _fallbackTitle(text);
    final lower = text.toLowerCase();
    final income = lower.contains('credited') || lower.contains('received') || lower.contains('deposited') || lower.contains('refund');
    setState(() {
      _templateId = matched?.id;
      _amount = amount;
      _title = title.trim();
      _income = income;
      _status = matched != null
          ? 'Matched template “${matched.name}”'
          : (amount != null ? 'Parsed with smart heuristics' : 'Could not find an amount — enter it manually');
      if (matched != null && state.categoryById(matched.categoryId) != null) _categoryId = matched.categoryId;
    });
  }

  Future<void> _save(AppState state) async {
    final amount = _amount;
    if (amount == null || amount <= 0) {
      Haptics.error();
      showMoneeSnack(context, 'No amount detected — add a limit or edit the message', error: true);
      return;
    }
    if (_accountId == null || state.accountById(_accountId) == null) {
      _accountId = state.accounts.isNotEmpty ? state.accounts.first.id : null;
    }
    if (_accountId == null) {
      showMoneeSnack(context, 'Add an account first', error: true);
      return;
    }
    var category = _categoryId;
    if (category == null || state.categoryById(category) == null) {
      final cats = state.categories.where((c) => c.isIncome == _income && c.id != kTransferCategory).toList();
      category = cats.isNotEmpty ? cats.first.id : (_income ? kFallbackIncomeCategory : kFallbackExpenseCategory);
    }
    final now = DateTime.now();
    final tx = Tx(
      id: state.newId(),
      title: _title.isEmpty ? 'Parsed transaction' : _title,
      amount: _income ? amount : -amount,
      categoryId: category,
      accountId: _accountId!,
      note: 'Imported from message',
      date: now,
      createdAt: now,
      updatedAt: now,
      isPaid: true,
      type: _income ? TxType.income : TxType.expense,
      recurrence: Recurrence.none,
      interval: 1,
      goalContribution: false,
    );
    await state.saveTransaction(tx);
    if (!mounted) return;
    Haptics.success();
    _messageController.clear();
    setState(() {
      _amount = null;
      _title = '';
      _status = '';
      _templateId = null;
    });
    showMoneeSnack(context, 'Added “${tx.title}” · ${state.signedMoney(tx.amount)}');
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final accounts = state.accounts.where((a) => !a.archived).toList();
    if (_accountId == null && accounts.isNotEmpty) _accountId = accounts.first.id;
    final cats = state.categories.where((c) => c.isIncome == _income && c.id != kTransferCategory).toList();
    if (_categoryId != null && !cats.any((c) => c.id == _categoryId)) _categoryId = null;

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 40 + context.bottomInset),
      children: [
        GlassCard(
          radius: 22,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: MoneeColors.indigo.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.sms_rounded, color: MoneeColors.indigo, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Paste a bank alert or payment SMS. Monee extracts the amount and merchant, then records it as a real transaction.',
                  style: context.texts.bodySmall?.copyWith(fontSize: 12, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _messageController,
          maxLines: 4,
          onChanged: (value) => _parse(state, value),
          style: context.texts.bodyMedium?.copyWith(color: context.colors.onSurface),
          decoration: InputDecoration(
            labelText: 'Bank alert or payment message',
            hintText: 'e.g. Rs.450.00 debited from A/c XX1234 at Starbucks on 12-05',
            alignLabelWithHint: true,
            prefixIcon: Padding(
              padding: const EdgeInsets.only(bottom: 54),
              child: Icon(Icons.message_rounded, size: 20, color: context.colors.onSurfaceVariant),
            ),
            suffixIcon: _messageController.text.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      _messageController.clear();
                      _parse(state, '');
                    },
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            TextButton.icon(
              onPressed: () async {
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                final text = data?.text ?? '';
                if (text.isEmpty) {
                  if (context.mounted) showMoneeSnack(context, 'Clipboard is empty', error: true);
                  return;
                }
                _messageController.text = text;
                _parse(state, text);
              },
              icon: const Icon(Icons.paste_rounded, size: 17),
              label: const Text('Paste from clipboard'),
            ),
            const Spacer(),
            if (_status.isNotEmpty)
              Flexible(
                child: Text(
                  _status,
                  textAlign: TextAlign.right,
                  style: context.texts.bodySmall?.copyWith(fontSize: 11, color: context.colors.primary, fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        if (_messageController.text.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          GlassCard(
            radius: 24,
            padding: const EdgeInsets.all(16),
            borderColor: context.colors.primary.withValues(alpha: 0.35),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded, size: 16, color: context.colors.primary),
                    const SizedBox(width: 8),
                    Text('PARSED PREVIEW', style: context.texts.labelSmall?.copyWith(letterSpacing: 0.9)),
                    const Spacer(),
                    if (_templateId != null)
                      TagBadge(label: 'Template', color: MoneeColors.sky, icon: Icons.bolt_rounded),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: ValueKey('title-$_title'),
                        initialValue: _title,
                        onChanged: (value) => _title = value,
                        decoration: const InputDecoration(labelText: 'Title', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 120,
                      child: TextFormField(
                        key: ValueKey('amount-${_amount ?? 0}'),
                        initialValue: _amount == null ? '' : _amount!.toStringAsFixed(2),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (value) => _amount = double.tryParse(value.replaceAll(',', '')),
                        decoration: const InputDecoration(labelText: 'Amount', isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ChoicePill(
                        label: 'Expense',
                        icon: Icons.north_east_rounded,
                        color: MoneeColors.coral,
                        selected: !_income,
                        onTap: () => setState(() => _income = false),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ChoicePill(
                        label: 'Income',
                        icon: Icons.south_west_rounded,
                        color: MoneeColors.mintDeep,
                        selected: _income,
                        onTap: () => setState(() => _income = true),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text('ACCOUNT', style: context.texts.labelSmall?.copyWith(letterSpacing: 0.8)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final a in accounts)
                      ChoicePill(
                        label: a.name,
                        icon: iconFor(a.icon),
                        color: Color(a.color),
                        selected: _accountId == a.id,
                        onTap: () => setState(() => _accountId = a.id),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('CATEGORY', style: context.texts.labelSmall?.copyWith(letterSpacing: 0.8)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in cats)
                      ChoicePill(
                        label: c.name,
                        icon: iconFor(c.icon),
                        color: Color(c.color),
                        selected: _categoryId == c.id,
                        onTap: () => setState(() => _categoryId = c.id),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                GradientButton(
                  label: 'Add transaction',
                  icon: Icons.check_rounded,
                  onPressed: () => _save(state),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Scanner templates', style: context.texts.titleMedium),
                  const SizedBox(height: 2),
                  Text('Teach Monee how your bank formats messages.', style: context.texts.bodySmall?.copyWith(fontSize: 11.5)),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: () => _showScannerEditor(context, null),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Add'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (state.scannerTemplates.isEmpty)
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Text(
              'No templates yet. Add one with “Contains” and optional text before/after markers to pull the exact title and amount from SMS alerts.',
              style: context.texts.bodySmall,
            ),
          )
        else
          for (final t in state.scannerTemplates) ...[
            GlassCard(
              radius: 20,
              padding: const EdgeInsets.all(14),
              onTap: () => _showScannerEditor(context, t),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: MoneeColors.indigo.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.bolt_rounded, color: MoneeColors.indigo, size: 19),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.name, style: context.texts.titleSmall),
                        const SizedBox(height: 2),
                        Text(
                          'Contains “${t.contains}” → ${state.categoryName(t.categoryId)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () async {
                      Haptics.tap();
                      await state.deleteScannerTemplate(t.id);
                    },
                    icon: Icon(Icons.delete_outline_rounded, size: 20, color: MoneeColors.coral),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

Future<void> _showScannerEditor(BuildContext context, ScannerTemplate? template) async {
  final state = context.read<AppState>();
  final controllers = List.generate(6, (i) => TextEditingController(text: template == null ? '' : [template.name, template.contains, template.titleBefore, template.titleAfter, template.amountBefore, template.amountAfter][i]));
  var categoryId = template?.categoryId ?? (state.categories.isNotEmpty ? state.categories.first.id : '');
  await showGlassSheet<void>(context, (sheetContext) {
    return StatefulBuilder(
      builder: (context, setSheetState) {
        Widget field(int i, String label, String hint) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: MoneeTextField(controller: controllers[i], label: label, hint: hint, icon: Icons.short_text_rounded),
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(
              title: template == null ? 'New scanner template' : 'Edit scanner template',
              subtitle: 'Markers are optional. Leave them empty to use smart heuristics.',
            ),
            field(0, 'Template name', 'e.g. HDFC debit alert'),
            field(1, 'Message contains', 'e.g. debited from A/c'),
            field(2, 'Title starts after', 'e.g. at '),
            field(3, 'Title ends before', 'e.g. on '),
            field(4, 'Amount starts after', 'e.g. Rs.'),
            field(5, 'Amount ends before', 'e.g. debited'),
            const FormSectionLabel('Default category'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in state.categories.where((c) => c.id != kTransferCategory))
                  ChoicePill(
                    label: c.name,
                    icon: iconFor(c.icon),
                    color: Color(c.color),
                    selected: categoryId == c.id,
                    onTap: () => setSheetState(() => categoryId = c.id),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            GradientButton(
              label: template == null ? 'Add template' : 'Save template',
              icon: Icons.check_rounded,
              onPressed: () async {
                final values = controllers.map((c) => c.text.trim()).toList();
                if (values[0].isEmpty || values[1].isEmpty) {
                  Haptics.error();
                  showMoneeSnack(sheetContext, 'A name and “message contains” are required', error: true);
                  return;
                }
                await state.saveScannerTemplate(
                  ScannerTemplate(
                    id: template?.id ?? state.newId(),
                    name: values[0],
                    contains: values[1],
                    titleBefore: values[2],
                    titleAfter: values[3],
                    amountBefore: values[4],
                    amountAfter: values[5],
                    categoryId: categoryId,
                    createdAt: template?.createdAt ?? DateTime.now(),
                  ),
                );
                if (sheetContext.mounted) Navigator.pop(sheetContext);
                if (context.mounted) {
                  Haptics.success();
                  showMoneeSnack(context, 'Scanner template saved');
                }
              },
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  });
  for (final c in controllers) {
    c.dispose();
  }
}
