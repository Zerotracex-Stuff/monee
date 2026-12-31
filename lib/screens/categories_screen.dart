import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../theme/ambient_background.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  bool _income = false;

  Future<void> _openEditor({Category? category, String? parentId}) async {
    Haptics.tap();
    await showGlassSheet<void>(
      context,
      (_) => _CategoryEditorSheet(
        category: category,
        initialParentId: parentId,
        initialIncome: category?.isIncome ?? _income,
      ),
    );
  }

  Future<void> _openActions(Category category) async {
    final state = context.read<AppState>();
    await showGlassSheet<void>(context, (sheetContext) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: category.name, subtitle: category.isIncome ? 'Income category' : 'Expense category'),
          SettingTile(
            icon: Icons.edit_rounded,
            title: 'Edit category',
            onTap: () {
              Navigator.pop(sheetContext);
              _openEditor(category: category);
            },
          ),
          if (category.parentId == null)
            SettingTile(
              icon: Icons.subdirectory_arrow_right_rounded,
              title: 'Add subcategory',
              subtitle: 'Nest a more specific category under this one',
              onTap: () {
                Navigator.pop(sheetContext);
                _openEditor(parentId: category.id);
              },
            ),
          if (category.id != kFallbackExpenseCategory && category.id != kFallbackIncomeCategory)
            SettingTile(
              icon: Icons.delete_outline_rounded,
              title: 'Delete category',
              subtitle: 'Transactions move to the default category',
              destructive: true,
              onTap: () async {
                Navigator.pop(sheetContext);
                final ok = await showConfirmDialog(
                  context,
                  title: 'Delete "${category.name}"?',
                  message: 'Its transactions will be moved to a default category. Subcategories will become top-level categories.',
                  confirmLabel: 'Delete',
                  danger: true,
                );
                if (!ok || !mounted) return;
                await state.deleteCategory(category.id);
                if (!context.mounted) return;
                Haptics.medium();
                showMoneeSnack(context, 'Category deleted');
              },
            ),
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final tops = state.categories
        .where((c) => c.isIncome == _income && c.parentId == null && c.id != kTransferCategory)
        .toList();
    final customCount = state.categories.where((c) => c.isIncome == _income && c.id != kTransferCategory).length;

    return AmbientScaffold(
      appBar: AppBar(
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(child: GlassIconButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop())),
        ),
        title: Text('Categories', style: context.texts.titleLarge),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: GlassIconButton(icon: Icons.add_rounded, tooltip: 'Add category', onTap: () => _openEditor()),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 40 + context.bottomInset),
        children: [
          GlassCard(
            radius: 18,
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                for (final income in const [false, true])
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        Haptics.tap();
                        setState(() => _income = income);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(
                          gradient: _income == income ? MoneeColors.primaryGradient(context.colors.primary.toARGB32()) : null,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              income ? Icons.south_west_rounded : Icons.north_east_rounded,
                              size: 16,
                              color: _income == income ? Colors.white : context.colors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              income ? 'Income' : 'Expenses',
                              style: context.texts.labelMedium?.copyWith(
                                color: _income == income ? Colors.white : context.colors.onSurfaceVariant,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
            child: Text(
              '$customCount ${_income ? 'income' : 'expense'} categor${customCount == 1 ? 'y' : 'ies'} · tap ⋮ to edit, add subcategories or delete',
              style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
            ),
          ),
          if (tops.isEmpty)
            GlassCard(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  Icon(Icons.category_rounded, size: 34, color: context.colors.onSurfaceVariant),
                  const SizedBox(height: 10),
                  Text('No categories yet', style: context.texts.titleSmall),
                  const SizedBox(height: 12),
                  SoftButton(label: 'Add a category', icon: Icons.add_rounded, onPressed: () => _openEditor()),
                ],
              ),
            )
          else
            for (final top in tops) ...[
              GlassCard(
                radius: 22,
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                child: Column(
                  children: [
                    _CategoryRow(
                      category: top,
                      isSub: false,
                      onTap: () => _openEditor(category: top),
                      onMore: () => _openActions(top),
                    ),
                    for (final child in state.subCategoriesOf(top.id))
                      Padding(
                        padding: const EdgeInsets.only(left: 22),
                        child: _CategoryRow(
                          category: child,
                          isSub: true,
                          onTap: () => _openEditor(category: child),
                          onMore: () => _openActions(child),
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => _openEditor(parentId: top.id),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Subcategory'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.only(left: 50, right: 8),
                          textStyle: const TextStyle(fontFamily: 'Manrope', fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  final Category category;
  final bool isSub;
  final VoidCallback onTap;
  final VoidCallback onMore;

  const _CategoryRow({required this.category, required this.isSub, required this.onTap, required this.onMore});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final color = Color(category.color);
    final count = state.transactions.where((t) => t.categoryId == category.id).length;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Row(
          children: [
            if (isSub)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Icon(Icons.subdirectory_arrow_right_rounded, size: 16, color: context.colors.onSurfaceVariant.withValues(alpha: 0.6)),
              ),
            Container(
              width: isSub ? 36 : 42,
              height: isSub ? 36 : 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(isSub ? 12 : 14),
              ),
              child: Icon(iconFor(category.icon), color: color, size: isSub ? 18 : 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(category.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.texts.titleSmall),
                  const SizedBox(height: 2),
                  Text('$count transaction${count == 1 ? '' : 's'}', style: context.texts.bodySmall?.copyWith(fontSize: 11)),
                ],
              ),
            ),
            IconButton(
              onPressed: onMore,
              icon: Icon(Icons.more_vert_rounded, size: 19, color: context.colors.onSurfaceVariant),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryEditorSheet extends StatefulWidget {
  final Category? category;
  final String? initialParentId;
  final bool initialIncome;

  const _CategoryEditorSheet({this.category, this.initialParentId, required this.initialIncome});

  @override
  State<_CategoryEditorSheet> createState() => _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends State<_CategoryEditorSheet> {
  late final TextEditingController _nameController;
  bool _income = false;
  String? _parentId;
  int _colorValue = 0xFF2EC4A0;
  String _icon = 'category';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final c = widget.category;
    _nameController = TextEditingController(text: c?.name ?? '');
    _income = c?.isIncome ?? widget.initialIncome;
    _parentId = c != null ? c.parentId : widget.initialParentId;
    _colorValue = c?.color ?? MoneeColors.palette[DateTime.now().millisecondsSinceEpoch % MoneeColors.palette.length].toARGB32();
    _icon = c?.icon ?? 'category';
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final state = context.read<AppState>();
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      Haptics.error();
      showMoneeSnack(context, 'Give the category a name', error: true);
      return;
    }
    if (_parentId == widget.category?.id) _parentId = null;
    setState(() => _saving = true);
    final existing = widget.category;
    final category = Category(
      id: existing?.id ?? state.newId(),
      name: name,
      color: _colorValue,
      icon: _icon,
      isIncome: _income,
      parentId: _parentId,
      sortOrder: existing?.sortOrder ?? (state.categories.isEmpty ? 0 : state.categories.map((c) => c.sortOrder).reduce((a, b) => a > b ? a : b) + 1),
      createdAt: existing?.createdAt ?? DateTime.now(),
    );
    await state.saveCategory(category);
    if (!mounted) return;
    final navigator = Navigator.of(context);
    navigator.pop();
    Haptics.success();
    showMoneeSnack(navigator.context, existing == null ? 'Category added' : 'Category updated');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final editing = widget.category != null;
    final parents = state.categories
        .where((c) => c.id != widget.category?.id && c.id != kTransferCategory && c.isIncome == _income && c.parentId == null)
        .toList();
    if (_parentId != null && !parents.any((c) => c.id == _parentId)) {
      _parentId = null;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: editing ? 'Edit category' : 'New category',
          subtitle: 'Group similar spending or income so budgets and insights stay sharp.',
        ),
        MoneeTextField(
          controller: _nameController,
          label: 'Category name',
          hint: 'e.g. Coffee & snacks',
          icon: Icons.category_rounded,
          textInputAction: TextInputAction.done,
        ),
        const FormSectionLabel('Type'),
        Row(
          children: [
            Expanded(
              child: ChoicePill(
                label: 'Expense',
                icon: Icons.north_east_rounded,
                color: MoneeColors.coral,
                selected: !_income,
                onTap: () => setState(() {
                  _income = false;
                  _parentId = null;
                }),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ChoicePill(
                label: 'Income',
                icon: Icons.south_west_rounded,
                color: MoneeColors.mintDeep,
                selected: _income,
                onTap: () => setState(() {
                  _income = true;
                  _parentId = null;
                }),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              ),
            ),
          ],
        ),
        const FormSectionLabel('Parent (optional)'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoicePill(
              label: 'None',
              selected: _parentId == null,
              onTap: () => setState(() => _parentId = null),
            ),
            for (final p in parents)
              ChoicePill(
                label: p.name,
                icon: iconFor(p.icon),
                color: Color(p.color),
                selected: _parentId == p.id,
                onTap: () => setState(() => _parentId = p.id),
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
          color: Color(_colorValue),
          onSelected: (value) => setState(() => _icon = value),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: SoftButton(label: 'Cancel', onPressed: () => Navigator.pop(context))),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: GradientButton(
                label: editing ? 'Save category' : 'Add category',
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
