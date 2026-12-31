import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../theme/ambient_background.dart';
import '../theme/app_theme.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/recede_route.dart';
import '../widgets/ui.dart';
import 'transaction_editor.dart';

class TransactionDetailScreen extends StatefulWidget {
  final String txId;
  const TransactionDetailScreen({super.key, required this.txId});

  @override
  State<TransactionDetailScreen> createState() => _TransactionDetailScreenState();
}

class _TransactionDetailScreenState extends State<TransactionDetailScreen> {
  bool _busy = false;

  Future<void> _duplicate(AppState state, Tx tx) async {
    if (_busy) return;
    setState(() => _busy = true);
    final now = DateTime.now();
    final copy = tx.copyWith(
      id: state.newId(),
      title: tx.title,
      date: now,
      createdAt: now,
      updatedAt: now,
      isPaid: true,
      linkedId: null,
    );
    await state.saveTransaction(copy);
    if (!mounted) return;
    setState(() => _busy = false);
    Haptics.success();
    showMoneeSnack(context, 'Duplicated "${tx.title}"');
  }

  Future<void> _saveAsTemplate(AppState state, Tx tx) async {
    final state2 = context.read<AppState>();
    final template = TxTemplate(
      id: state.newId(),
      name: tx.title.isEmpty ? 'Quick transaction' : tx.title,
      title: tx.title,
      amount: tx.amount.abs(),
      categoryId: tx.categoryId,
      accountId: tx.accountId,
      type: tx.amount >= 0 ? TxType.income : TxType.expense,
      note: tx.note,
      icon: state2.categoryIconName(tx.categoryId),
      createdAt: DateTime.now(),
    );
    await state.saveTemplate(template);
    if (!mounted) return;
    Haptics.success();
    showMoneeSnack(context, 'Saved as template');
  }

  Future<void> _delete(AppState state, Tx tx) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete transaction?',
      message: '"${tx.title}" will be removed. You can undo this right after.',
      confirmLabel: 'Delete',
      danger: true,
    );
    if (!confirmed || !mounted) return;
    final navigator = Navigator.of(context);
    final messengerContext = navigator.context;
    await state.deleteTransaction(tx.id);
    if (!mounted) return;
    navigator.pop();
    Haptics.medium();
    showMoneeSnack(
      messengerContext,
      'Deleted "${tx.title}"',
      actionLabel: 'Undo',
      onAction: () => state.undoDeleteTransaction(),
    );
  }

  Future<void> _share(AppState state, Tx tx) async {
    final text = '${tx.title}\n${state.signedMoney(tx.amount, currency: state.accountById(tx.accountId)?.currency)} · '
        '${state.categoryName(tx.categoryId)}\n${state.formatDate(tx.date)} · ${state.accountName(tx.accountId)}'
        '${tx.note.isNotEmpty ? '\n${tx.note}' : ''}\n— recorded with Monee';
    try {
      await SharePlus.instance.share(ShareParams(text: text, subject: tx.title));
    } catch (_) {
      if (mounted) showMoneeSnack(context, 'Sharing is not available on this device', error: true);
    }
  }

  Future<void> _openActions(AppState state, Tx tx) async {
    await showGlassSheet<void>(context, (sheetContext) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: tx.title.isEmpty ? 'Transaction' : tx.title, subtitle: 'Choose an action'),
          SettingTile(
            icon: Icons.edit_rounded,
            title: 'Edit transaction',
            onTap: () {
              Navigator.pop(sheetContext);
              Navigator.of(context).push(
                RecedePageRoute<void>(stack: true, builder: (_) => TransactionEditorScreen(txId: tx.id)),
              );
            },
          ),
          SettingTile(
            icon: tx.isPaid ? Icons.remove_done_rounded : Icons.check_circle_rounded,
            title: tx.isPaid ? 'Mark as unpaid' : 'Mark as paid',
            onTap: () async {
              Navigator.pop(sheetContext);
              await state.togglePaid(tx.id);
              Haptics.success();
            },
          ),
          SettingTile(
            icon: Icons.copy_all_rounded,
            title: 'Duplicate for today',
            onTap: () {
              Navigator.pop(sheetContext);
              _duplicate(state, tx);
            },
          ),
          SettingTile(
            icon: Icons.bookmark_add_rounded,
            title: 'Save as template',
            subtitle: 'Reuse this transaction in one tap',
            onTap: () {
              Navigator.pop(sheetContext);
              _saveAsTemplate(state, tx);
            },
          ),
          SettingTile(
            icon: Icons.ios_share_rounded,
            title: 'Share summary',
            onTap: () {
              Navigator.pop(sheetContext);
              _share(state, tx);
            },
          ),
          SettingTile(
            icon: Icons.delete_outline_rounded,
            title: 'Delete transaction',
            destructive: true,
            onTap: () {
              Navigator.pop(sheetContext);
              _delete(state, tx);
            },
          ),
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final tx = state.txById(widget.txId);
    final accent = Color(state.settings.accent);
    return RecedeOnPush(
      child: AmbientScaffold(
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
        title: Text(tx == null ? 'Transaction' : 'Details', style: context.texts.titleLarge),
        actions: [
          if (tx != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: GlassIconButton(
                icon: Icons.more_horiz_rounded,
                onTap: () => _openActions(state, tx),
              ),
            ),
        ],
      ),
      body: tx == null
          ? EmptyState(
              icon: Icons.receipt_long_rounded,
              title: 'Transaction not found',
              message: 'It may have been deleted.',
              actionLabel: 'Go back',
              onAction: () => Navigator.of(context).maybePop(),
            )
          : SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 32 + context.bottomInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (tx.photoPath != null && tx.photoPath!.isNotEmpty) ...[
                    Hero(
                      tag: txHeroTag(tx.id),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: AspectRatio(
                          aspectRatio: 4 / 3,
                          child: Image.file(
                            File(tx.photoPath!),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              color: context.softSurface,
                              alignment: Alignment.center,
                              child: Icon(Icons.broken_image_rounded, size: 48, color: context.colors.onSurfaceVariant),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                  GlassCard(
                    radius: 28,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Hero(
                          tag: 'tx-avatar-${tx.id}',
                          child: CategoryAvatar(categoryId: tx.categoryId, size: 60),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          tx.title.isEmpty ? tx.type.label : tx.title,
                          textAlign: TextAlign.center,
                          style: context.texts.headlineMedium,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            TxTypeBadge(tx.type),
                            if (!tx.isPaid) const TagBadge(label: 'Unpaid', color: MoneeColors.amber, icon: Icons.schedule_rounded),
                            if (tx.excludeFromBudget)
                              const TagBadge(
                                label: 'Excluded from budgets',
                                color: MoneeColors.slate,
                                icon: Icons.filter_alt_off_rounded,
                              ),
                            if (tx.recurrence != Recurrence.none)
                              TagBadge(
                                label: tx.interval > 1 ? 'Every ${tx.interval} ${tx.recurrence.label.toLowerCase()}' : tx.recurrence.label,
                                color: MoneeColors.sky,
                                icon: Icons.event_repeat_rounded,
                              ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: MoneyText(
                            tx.amount,
                            signed: true,
                            currency: state.accountById(tx.accountId)?.currency,
                            style: context.texts.displayMedium?.copyWith(
                              fontFamily: 'Sora',
                              fontSize: 40,
                              color: tx.amount >= 0 ? MoneeColors.mintDeep : context.colors.onSurface,
                            ),
                            alignment: Alignment.center,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${state.formatDate(tx.date)} · ${state.formatTime(tx.date)}',
                          style: context.texts.bodySmall,
                        ),
                        const SizedBox(height: 20),
                        Divider(color: context.colors.outline.withValues(alpha: 0.3)),
                        const SizedBox(height: 12),
                        _DetailRow(
                          icon: Icons.account_balance_wallet_rounded,
                          label: 'Account',
                          value: state.accountName(tx.accountId),
                        ),
                        _DetailRow(
                          icon: Icons.category_rounded,
                          label: 'Category',
                          value: state.categoryName(tx.categoryId),
                        ),
                        if (tx.endDate != null)
                          _DetailRow(
                            icon: Icons.event_busy_rounded,
                            label: 'Repeats until',
                            value: state.formatDate(tx.endDate!),
                          ),
                        if (tx.goalId != null)
                          _DetailRow(
                            icon: Icons.flag_rounded,
                            label: 'Linked goal',
                            value: state.goalById(tx.goalId)?.name ?? 'Goal',
                          ),
                        _DetailRow(
                          icon: Icons.history_rounded,
                          label: 'Last updated',
                          value: '${state.formatDate(tx.updatedAt)} · ${state.formatTime(tx.updatedAt)}',
                        ),
                      ],
                    ),
                  ),
                  if (tx.note.trim().isNotEmpty) ...[
                    const SizedBox(height: 16),
                    GlassCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.notes_rounded, size: 17, color: context.colors.onSurfaceVariant),
                              const SizedBox(width: 8),
                              Text('NOTE', style: context.texts.labelSmall?.copyWith(letterSpacing: 0.9)),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(tx.note, style: context.texts.bodyLarge),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: SoftButton(
                          label: 'Edit',
                          icon: Icons.edit_rounded,
                          onPressed: () {
                            Navigator.of(context).push(
                              RecedePageRoute<void>(stack: true, builder: (_) => TransactionEditorScreen(txId: tx.id)),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GradientButton(
                          label: tx.isPaid ? 'Mark unpaid' : 'Mark paid',
                          icon: tx.isPaid ? Icons.undo_rounded : Icons.check_rounded,
                          gradient: LinearGradient(
                            colors: tx.isPaid
                                ? [const Color(0xFF64748B), const Color(0xFF475569)]
                                : [accent, Color.lerp(accent, MoneeColors.indigo, 0.5)!],
                          ),
                          onPressed: () async {
                            await state.togglePaid(tx.id);
                            Haptics.success();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, size: 18, color: context.colors.onSurfaceVariant),
          const SizedBox(width: 12),
          Text(label, style: context.texts.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.texts.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}
