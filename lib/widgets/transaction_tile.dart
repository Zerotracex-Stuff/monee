import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';
import 'ui.dart';

String txHeroTag(String id) => 'tx-photo-$id';

/// Row used inside grouped transaction lists.
class TransactionTile extends StatelessWidget {
  final Tx tx;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool selecting;
  final bool heroEnabled;
  final bool showDate;

  /// Optional widget rendered under the row inside the same tile, e.g. the
  /// inline Retry / Cancel footer for an auto-recorded Scan & pay expense.
  final Widget? footer;

  const TransactionTile({
    super.key,
    required this.tx,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.selecting = false,
    this.heroEnabled = false,
    this.showDate = false,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final category = state.categoryById(tx.categoryId);
    final color = Color(category?.color ?? 0xFF94A3B8);
    final isIncome = tx.amount >= 0;
    final hasPhoto = tx.photoPath != null && tx.photoPath!.isNotEmpty;
    final date = state.formatDateShort(tx.date);
    final subtitleParts = <String>[
      state.categoryName(tx.categoryId),
      state.accountName(tx.accountId),
      if (showDate) date,
    ];
    final amountColor = !tx.isPaid
        ? context.colors.onSurfaceVariant
        : isIncome
            ? context.colors.primary
            : context.colors.error;

    Widget leading;
    if (selecting) {
      leading = AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? context.colors.primary : Colors.transparent,
          border: Border.all(
            color: selected ? context.colors.primary : context.colors.onSurfaceVariant.withValues(alpha: 0.5),
            width: 2,
          ),
        ),
        child: selected ? const Icon(Icons.check_rounded, size: 20, color: Colors.white) : null,
      );
    } else if (hasPhoto) {
      final fallback = CategoryAvatar(categoryId: tx.categoryId, size: 44);
      Widget image = ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.file(
          File(tx.photoPath!),
          width: 44,
          height: 44,
          fit: BoxFit.cover,
          cacheWidth: 180,
          errorBuilder: (_, __, ___) => fallback,
        ),
      );
      if (heroEnabled) {
        image = Hero(tag: txHeroTag(tx.id), child: image);
      }
      leading = image;
    } else {
      leading = CategoryAvatar(categoryId: tx.categoryId, size: 44);
    }

    return Material(
      color: Colors.transparent,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: selected ? context.colors.primary.withValues(alpha: 0.10) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              onLongPress: onLongPress,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tx.title.isEmpty ? tx.type.label : tx.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.titleSmall?.copyWith(
                        color: tx.isPaid ? null : context.colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (tx.type.isSpecial || tx.recurrence != Recurrence.none) ...[
                          Icon(
                            tx.type == TxType.subscription
                                ? Icons.autorenew_rounded
                                : (tx.type == TxType.repetitive || tx.recurrence != Recurrence.none
                                    ? Icons.event_repeat_rounded
                                    : Icons.schedule_rounded),
                            size: 12,
                            color: color,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(
                            subtitleParts.join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.texts.bodySmall?.copyWith(fontSize: 12),
                          ),
                        ),
                        if (!tx.isPaid) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: MoneeColors.amber,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  MoneyText(
                    tx.amount,
                    signed: true,
                    absolute: true,
                    style: context.texts.titleSmall?.copyWith(
                      fontSize: 14.5,
                      color: amountColor,
                      fontWeight: FontWeight.w800,
                    ),
                    alignment: Alignment.centerRight,
                  ),
                  if (!tx.isPaid) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Unpaid',
                      style: context.texts.labelSmall?.copyWith(
                        fontSize: 10,
                        color: MoneeColors.amber,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ] else if (tx.type != TxType.expense && tx.type != TxType.income) ...[
                    const SizedBox(height: 2),
                    Text(
                      tx.type.label,
                      style: context.texts.labelSmall?.copyWith(fontSize: 10, letterSpacing: 0.1),
                    ),
                  ],
                ],
              ),
                  ],
                ),
              ),
            ),
            if (footer != null) footer!,
          ],
        ),
      ),
    );
  }
}

/// Small selectable transaction row used in pickers and previews.
class MiniTxRow extends StatelessWidget {
  final Tx tx;
  const MiniTxRow({super.key, required this.tx});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CategoryAvatar(categoryId: tx.categoryId, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.texts.titleSmall,
                ),
                Text(
                  '${state.formatDate(tx.date)} · ${state.accountName(tx.accountId)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ),
          MoneyText(
            tx.amount,
            signed: true,
            absolute: true,
            style: context.texts.labelLarge?.copyWith(
              color: tx.amount >= 0 ? context.colors.primary : context.colors.error,
            ),
            alignment: Alignment.centerRight,
          ),
        ],
      ),
    );
  }
}
