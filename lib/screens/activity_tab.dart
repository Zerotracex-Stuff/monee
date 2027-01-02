import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';
import '../widgets/recede_route.dart';
import '../widgets/retry_cancel_bar.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/ui.dart';
import 'transaction_detail.dart';

class ActivityTab extends StatefulWidget {
  const ActivityTab({super.key});

  @override
  State<ActivityTab> createState() => _ActivityTabState();
}

class _ActivityTabState extends State<ActivityTab> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String _typeFilter = 'all';
  String? _accountFilter;
  String? _categoryFilter;
  DateTimeRange? _range;
  String _sort = 'newest';

  bool _selecting = false;
  final Set<String> _selected = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasAdvancedFilter =>
      _accountFilter != null || _categoryFilter != null || _range != null || _sort != 'newest';

  int get _activeFilterCount {
    var count = 0;
    if (_accountFilter != null) count++;
    if (_categoryFilter != null) count++;
    if (_range != null) count++;
    if (_sort != 'newest') count++;
    return count;
  }

  List<Tx> _filtered(AppState state) {
    final q = _query.trim().toLowerCase();
    final list = state.transactions.where((tx) {
      if (_typeFilter == 'expense' && !(tx.amount < 0 && tx.type != TxType.transfer)) return false;
      if (_typeFilter == 'income' && !(tx.amount >= 0 && tx.type != TxType.transfer)) return false;
      if (_typeFilter == 'special' && !tx.type.isSpecial) return false;
      if (_typeFilter == 'unpaid' && tx.isPaid) return false;
      if (_accountFilter != null && tx.accountId != _accountFilter) return false;
      if (_categoryFilter != null && state.topCategoryId(tx.categoryId) != _categoryFilter) return false;
      if (_range != null) {
        final day = state.dateOnly(tx.date);
        final start = state.dateOnly(_range!.start);
        final end = state.dateOnly(_range!.end);
        if (day.isBefore(start) || day.isAfter(end)) return false;
      }
      if (q.isNotEmpty) {
        final haystack = '${tx.title} ${tx.note} ${state.categoryName(tx.categoryId)} ${state.accountName(tx.accountId)} ${tx.type.label}'.toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList();

    switch (_sort) {
      case 'oldest':
        list.sort((a, b) => a.date.compareTo(b.date));
      case 'highest':
        list.sort((a, b) => b.amount.abs().compareTo(a.amount.abs()));
      case 'lowest':
        list.sort((a, b) => a.amount.abs().compareTo(b.amount.abs()));
      default:
        list.sort((a, b) => b.date.compareTo(a.date));
    }
    return list;
  }

  void _toggleSelect(Tx tx) {
    Haptics.tap();
    setState(() {
      _selecting = true;
      if (_selected.contains(tx.id)) {
        _selected.remove(tx.id);
        if (_selected.isEmpty) _selecting = false;
      } else {
        _selected.add(tx.id);
      }
    });
  }

  void _exitSelection() {
    Haptics.tap();
    setState(() {
      _selecting = false;
      _selected.clear();
    });
  }

  Future<void> _bulkTogglePaid(AppState state) async {
    final ids = _selected.toList();
    if (ids.isEmpty) return;
    var count = 0;
    for (final id in ids) {
      final tx = state.txById(id);
      if (tx != null && !tx.isPaid) {
        await state.togglePaid(id);
        count++;
      }
    }
    if (!mounted) return;
    _exitSelection();
    Haptics.success();
    showMoneeSnack(context, count == 0 ? 'Selected items are already paid' : 'Marked $count as paid');
  }

  Future<void> _bulkDelete(AppState state) async {
    final ids = _selected.toList();
    if (ids.isEmpty) return;
    final ok = await showConfirmDialog(
      context,
      title: 'Delete ${ids.length} transaction${ids.length == 1 ? '' : 's'}?',
      message: 'This cannot be undone from here. Linked transfers are removed with them.',
      confirmLabel: 'Delete',
      danger: true,
    );
    if (!ok || !mounted) return;
    for (final id in ids) {
      await state.deleteTransaction(id, log: false);
    }
    if (!mounted) return;
    _exitSelection();
    Haptics.medium();
    showMoneeSnack(context, 'Deleted ${ids.length} transaction${ids.length == 1 ? '' : 's'}');
  }

  Future<void> _cancelUpiAttempt(AppState state, String txId) async {
    final removed = await state.cancelUpiAttempt(txId);
    if (!removed || !mounted) return;
    Haptics.medium();
    showMoneeSnack(
      context,
      'Payment removed',
      actionLabel: 'Undo',
      onAction: () => state.undoDeleteTransaction(),
    );
  }

  Future<void> _openFilters() async {
    var account = _accountFilter;
    var category = _categoryFilter;
    var range = _range;
    var sort = _sort;
    final state = context.read<AppState>();

    await showGlassSheet<void>(context, (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          Widget label(String text) => Padding(
                padding: const EdgeInsets.only(top: 18, bottom: 10),
                child: Text(text, style: context.texts.labelSmall),
              );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(
                title: 'Filter & sort',
                subtitle: '${_activeFilterCount} advanced filter${_activeFilterCount == 1 ? '' : 's'} active',
                trailing: TextButton(
                  onPressed: () {
                    Haptics.tap();
                    setSheetState(() {
                      account = null;
                      category = null;
                      range = null;
                      sort = 'newest';
                    });
                  },
                  child: const Text('Reset'),
                ),
              ),
              label('Account'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoicePill(
                    label: 'All accounts',
                    selected: account == null,
                    onTap: () => setSheetState(() => account = null),
                  ),
                  for (final a in state.accounts)
                    ChoicePill(
                      label: a.name,
                      icon: iconFor(a.icon),
                      color: Color(a.color),
                      selected: account == a.id,
                      onTap: () => setSheetState(() => account = a.id),
                    ),
                ],
              ),
              label('Category'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoicePill(
                    label: 'All categories',
                    selected: category == null,
                    onTap: () => setSheetState(() => category = null),
                  ),
                  for (final c in state.categories.where((c) => c.parentId == null && c.id != kTransferCategory))
                    ChoicePill(
                      label: c.name,
                      icon: iconFor(c.icon),
                      color: Color(c.color),
                      selected: category == c.id,
                      onTap: () => setSheetState(() => category = c.id),
                    ),
                ],
              ),
              label('Date range'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoicePill(
                    label: 'Any time',
                    selected: range == null,
                    onTap: () => setSheetState(() => range = null),
                  ),
                  ChoicePill(
                    label: 'This month',
                    selected: range != null && _sameMonth(range!.start, DateTime.now()),
                    onTap: () {
                      final now = DateTime.now();
                      setSheetState(() => range = DateTimeRange(start: DateTime(now.year, now.month, 1), end: DateTime(now.year, now.month + 1, 0)));
                    },
                  ),
                  ChoicePill(
                    label: 'Last 30 days',
                    selected: false,
                    onTap: () {
                      final now = DateTime.now();
                      setSheetState(() => range = DateTimeRange(start: now.subtract(const Duration(days: 29)), end: now));
                    },
                  ),
                  ChoicePill(
                    label: 'This year',
                    selected: range != null && range!.start.year == DateTime.now().year && range!.start.month == 1 && range!.start.day == 1,
                    onTap: () {
                      final now = DateTime.now();
                      setSheetState(() => range = DateTimeRange(start: DateTime(now.year, 1, 1), end: DateTime(now.year, 12, 31)));
                    },
                  ),
                  ChoicePill(
                    label: range != null && !_isQuickRange(range) ? '${state.formatDateShort(range!.start)} – ${state.formatDateShort(range!.end)}' : 'Custom…',
                    icon: Icons.date_range_rounded,
                    selected: range != null && !_isQuickRange(range),
                    onTap: () async {
                      final picked = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                        initialDateRange: range,
                      );
                      if (picked != null) setSheetState(() => range = picked);
                    },
                  ),
                ],
              ),
              label('Sort by'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in const {
                    'newest': 'Newest first',
                    'oldest': 'Oldest first',
                    'highest': 'Highest amount',
                    'lowest': 'Lowest amount',
                  }.entries)
                    ChoicePill(
                      label: entry.value,
                      selected: sort == entry.key,
                      onTap: () => setSheetState(() => sort = entry.key),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              GradientButton(
                label: 'Show results',
                icon: Icons.check_rounded,
                onPressed: () {
                  setState(() {
                    _accountFilter = account;
                    _categoryFilter = category;
                    _range = range;
                    _sort = sort;
                  });
                  Navigator.pop(sheetContext);
                },
              ),
            ],
          );
        },
      );
    });
  }

  bool _sameMonth(DateTime a, DateTime b) => a.year == b.year && a.month == b.month;

  bool _isQuickRange(DateTimeRange? range) {
    if (range == null) return false;
    final r = range;
    final now = DateTime.now();
    if (_sameMonth(r.start, now) && r.start.day == 1) return true;
    if (r.start.year == now.year && r.start.month == 1 && r.start.day == 1 && r.end.month == 12) return true;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    // Drop selections that no longer exist.
    _selected.removeWhere((id) => state.txById(id) == null);
    final filtered = _filtered(state);

    // Summary for paid, non-transfer transactions in the current result set.
    var income = 0.0;
    var expense = 0.0;
    for (final tx in filtered) {
      if (!tx.isPaid || tx.type == TxType.transfer) continue;
      if (tx.amount >= 0) {
        income += tx.amount;
      } else {
        expense += -tx.amount;
      }
    }

    final groups = <_TxGroup>[];
    if (_sort == 'newest' || _sort == 'oldest') {
      for (final tx in filtered) {
        final day = state.dateOnly(tx.date);
        if (groups.isEmpty || groups.last.date != day) {
          groups.add(_TxGroup(date: day));
        }
        groups.last.items.add(tx);
      }
    } else if (filtered.isNotEmpty) {
      groups.add(_TxGroup(date: null, title: _sort == 'highest' ? 'Largest first' : 'Smallest first')..items.addAll(filtered));
    }

    final now = state.dateOnly(DateTime.now());

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, context.topInset + 10, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(context, state, filtered.length),
                const SizedBox(height: 16),
                if (!_selecting) ...[
                  _SearchField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _query = value),
                    onClear: () {
                      _searchController.clear();
                      setState(() => _query = '');
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                for (final entry in const {
                  'all': 'All',
                  'expense': 'Expenses',
                  'income': 'Income',
                  'special': 'Special',
                  'unpaid': 'Unpaid',
                }.entries) ...[
                  ChoicePill(
                    label: entry.value,
                    selected: _typeFilter == entry.key,
                    onTap: () => setState(() => _typeFilter = entry.key),
                  ),
                  const SizedBox(width: 8),
                ],
                if (_hasAdvancedFilter)
                  ChoicePill(
                    label: 'Clear filters',
                    icon: Icons.filter_alt_off_rounded,
                    color: MoneeColors.coral,
                    selected: false,
                    onTap: () {
                      setState(() {
                        _accountFilter = null;
                        _categoryFilter = null;
                        _range = null;
                        _sort = 'newest';
                      });
                    },
                  ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: GlassCard(
              radius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: _SummaryCell(
                      label: 'Income',
                      child: MoneyText(
                        income,
                        compact: true,
                        style: context.texts.titleMedium?.copyWith(color: MoneeColors.mintDeep, fontFamily: 'Sora'),
                      ),
                    ),
                  ),
                  Container(width: 1, height: 34, color: context.colors.outline.withValues(alpha: 0.35)),
                  Expanded(
                    child: _SummaryCell(
                      label: 'Expenses',
                      child: MoneyText(
                        expense,
                        compact: true,
                        style: context.texts.titleMedium?.copyWith(color: MoneeColors.coral, fontFamily: 'Sora'),
                      ),
                    ),
                  ),
                  Container(width: 1, height: 34, color: context.colors.outline.withValues(alpha: 0.35)),
                  Expanded(
                    child: _SummaryCell(
                      label: 'Net',
                      child: MoneyText(
                        income - expense,
                        compact: true,
                        signed: true,
                        style: context.texts.titleMedium?.copyWith(
                          color: income - expense >= 0 ? MoneeColors.mintDeep : MoneeColors.coral,
                          fontFamily: 'Sora',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (filtered.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.only(bottom: kDockClearance + 24),
              child: EmptyState(
                icon: state.transactions.isEmpty ? Icons.receipt_long_rounded : Icons.search_off_rounded,
                title: state.transactions.isEmpty ? 'No transactions yet' : 'Nothing matches',
                message: state.transactions.isEmpty
                    ? 'Tap the + button to record your first expense or income.'
                    : 'Try a different search, filter or date range.',
                actionLabel: state.transactions.isEmpty ? null : 'Clear search & filters',
                onAction: state.transactions.isEmpty
                    ? null
                    : () {
                        _searchController.clear();
                        setState(() {
                          _query = '';
                          _typeFilter = 'all';
                          _accountFilter = null;
                          _categoryFilter = null;
                          _range = null;
                          _sort = 'newest';
                        });
                      },
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList.builder(
              itemCount: groups.length,
              itemBuilder: (context, index) {
                final group = groups[index];
                final total = group.items.where((t) => t.isPaid).fold<double>(0, (sum, t) => sum + t.amount);
                final label = group.date == null
                    ? (group.title ?? 'Transactions')
                    : group.date == now
                        ? 'Today'
                        : group.date == now.subtract(const Duration(days: 1))
                            ? 'Yesterday'
                            : DateFormat('EEE, MMM d, yyyy').format(group.date!);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
                      child: Row(
                        children: [
                          Text(label, style: context.texts.labelMedium?.copyWith(color: context.colors.onSurfaceVariant)),
                          const Spacer(),
                          if (group.date != null)
                            Text(
                              state.signedMoney(total),
                              style: context.texts.labelMedium?.copyWith(
                                color: total > 0
                                    ? context.colors.primary
                                    : (total < 0 ? context.colors.error : context.colors.onSurfaceVariant),
                              ),
                            ),
                        ],
                      ),
                    ),
                    GlassCard(
                      radius: 22,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          for (var i = 0; i < group.items.length; i++) ...[
                            TransactionTile(
                              tx: group.items[i],
                              selected: _selected.contains(group.items[i].id),
                              selecting: _selecting,
                              heroEnabled: true,
                              footer: !_selecting && state.upiAttemptFor(group.items[i].id) != null
                                  ? RetryCancelBar(
                                      txId: group.items[i].id,
                                      onCancel: () => _cancelUpiAttempt(state, group.items[i].id),
                                    )
                                  : null,
                              onTap: () {
                                if (_selecting) {
                                  _toggleSelect(group.items[i]);
                                } else {
                                  Haptics.tap();
                                  Navigator.of(context).push(
                                    RecedePageRoute<void>(
                                      stack: true,
                                      builder: (_) => TransactionDetailScreen(txId: group.items[i].id),
                                    ),
                                  );
                                }
                              },
                              onLongPress: () {
                                Haptics.medium();
                                if (!_selecting) {
                                  setState(() {
                                    _selecting = true;
                                    _selected.add(group.items[i].id);
                                  });
                                } else {
                                  _toggleSelect(group.items[i]);
                                }
                              },
                            ),
                            if (i != group.items.length - 1)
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
              },
            ),
          ),
        SliverToBoxAdapter(
          child: SizedBox(height: kDockClearance + context.bottomInset + 24),
        ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, AppState state, int resultCount) {
    if (_selecting) {
      return Row(
        children: [
          GlassIconButton(icon: Icons.close_rounded, onTap: _exitSelection),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${_selected.length} selected', style: context.texts.headlineMedium),
                TextButton(
                  onPressed: () {
                    Haptics.tap();
                    setState(() {
                      if (_selected.length == resultCount) {
                        _selected.clear();
                        _selecting = false;
                      } else {
                        _selected
                          ..clear()
                          ..addAll(_filtered(state).map((t) => t.id));
                      }
                    });
                  },
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    alignment: Alignment.centerLeft,
                  ),
                  child: Text(_selected.length == resultCount && resultCount > 0 ? 'Clear all' : 'Select all ($resultCount)'),
                ),
              ],
            ),
          ),
          GlassIconButton(
            icon: Icons.check_circle_outline_rounded,
            tooltip: 'Mark paid',
            onTap: () => _bulkTogglePaid(state),
          ),
          const SizedBox(width: 8),
          GlassIconButton(
            icon: Icons.delete_outline_rounded,
            iconColor: MoneeColors.coral,
            tooltip: 'Delete selected',
            onTap: () => _bulkDelete(state),
          ),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Activity', style: context.texts.displaySmall),
              const SizedBox(height: 2),
              Text(
                '$resultCount transaction${resultCount == 1 ? '' : 's'}${_hasAdvancedFilter ? ' · filtered' : ''}',
                style: context.texts.bodySmall,
              ),
            ],
          ),
        ),
        Stack(
          clipBehavior: Clip.none,
          children: [
            GlassIconButton(icon: Icons.tune_rounded, tooltip: 'Filter and sort', onTap: _openFilters),
            if (_activeFilterCount > 0)
              Positioned(
                top: -3,
                right: -3,
                child: Container(
                  width: 18,
                  height: 18,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.colors.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: context.isDark ? MoneeColors.bgDark : Colors.white, width: 2),
                  ),
                  child: Text(
                    '$_activeFilterCount',
                    style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _TxGroup {
  final DateTime? date;
  final String? title;
  final List<Tx> items = [];
  _TxGroup({this.date, this.title});
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _SearchField({required this.controller, required this.onChanged, required this.onClear});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: context.isDark ? Colors.white.withValues(alpha: 0.10) : Colors.white,
        ),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: context.texts.bodyLarge,
        decoration: InputDecoration(
          hintText: 'Search title, note, category or account',
          hintStyle: context.texts.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant.withValues(alpha: 0.75)),
          prefixIcon: Icon(Icons.search_rounded, size: 21, color: context.colors.onSurfaceVariant),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  onPressed: onClear,
                  icon: Icon(Icons.close_rounded, size: 18, color: context.colors.onSurfaceVariant),
                ),
          filled: false,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
    );
  }
}

class _SummaryCell extends StatelessWidget {
  final String label;
  final Widget child;
  const _SummaryCell({required this.label, required this.child});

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
