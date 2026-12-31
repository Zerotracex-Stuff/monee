import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../theme/ambient_background.dart';
import '../theme/app_theme.dart';
import '../widgets/recede_route.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/ui.dart';
import 'transaction_detail.dart';

class DataScreen extends StatefulWidget {
  const DataScreen({super.key});

  @override
  State<DataScreen> createState() => _DataScreenState();
}

class _DataScreenState extends State<DataScreen> {
  bool _busy = false;
  String _busyLabel = '';

  Future<void> _run(String label, Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _busyLabel = label;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) showMoneeSnack(context, 'Something went wrong: $e', error: true);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyLabel = '';
        });
      }
    }
  }

  Future<void> _shareBackupFile() async {
    final state = context.read<AppState>();
    final path = await state.exportBackupToFile();
    await SharePlus.instance.share(
      ShareParams(
        text: 'Monee backup — restore it from Settings → Backup & data → Restore backup.',
        subject: 'Monee backup',
        files: [XFile(path)],
      ),
    );
  }

  Future<void> _shareBackupText() async {
    final state = context.read<AppState>();
    final json = const JsonEncoder.withIndent('  ').convert(state.buildBackup().toJson());
    await Clipboard.setData(ClipboardData(text: json));
    if (mounted) showMoneeSnack(context, 'Backup JSON copied to clipboard (${(json.length / 1024).toStringAsFixed(1)} KB)');
  }

  Future<void> _shareCsv() async {
    final state = context.read<AppState>();
    final csv = state.exportCsv();
    await SharePlus.instance.share(
      ShareParams(
        text: 'Monee transactions CSV export\n\n$csv',
        subject: 'Monee CSV export',
      ),
    );
  }

  Future<void> _restoreFromPicked() async {
    final state = context.read<AppState>();
    final picked = await FilePicker.pickFiles(
      dialogTitle: 'Choose a Monee backup (.json)',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (picked.isEmpty || !mounted) return;
    final file = picked.first;
    final raw = utf8.decode(await file.readAsBytes());
    if (!mounted) return;
    final ok = await showConfirmDialog(
      context,
      title: 'Replace all data with this backup?',
      message: 'Every account, transaction, budget and goal on this device will be replaced by the contents of "${file.name}". This cannot be undone.',
      confirmLabel: 'Restore backup',
      danger: true,
    );
    if (!ok || !mounted) return;
    final restored = await state.restoreBackupJson(raw, replace: true);
    if (!mounted) return;
    if (restored) {
      Haptics.success();
      showMoneeSnack(context, 'Backup restored successfully');
    } else {
      Haptics.error();
      showMoneeSnack(context, 'That file is not a valid Monee backup', error: true);
    }
  }

  Future<void> _importCsv() async {
    final state = context.read<AppState>();
    final picked = await FilePicker.pickFiles(
      dialogTitle: 'Choose a CSV file',
      type: FileType.custom,
      allowedExtensions: const ['csv', 'txt'],
    );
    if (picked.isEmpty || !mounted) return;
    final raw = utf8.decode(await picked.first.readAsBytes());
    final count = await state.importCsv(raw);
    if (!mounted) return;
    if (count > 0) {
      Haptics.success();
      showMoneeSnack(context, 'Imported $count transaction${count == 1 ? '' : 's'}');
    } else {
      showMoneeSnack(context, 'No transactions found. Expected columns: date, title, amount, currency, account, category, note.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final now = DateTime.now();
    final upcoming = state.transactions.where((tx) {
      if (!tx.isPaid) return true;
      return tx.recurrence != Recurrence.none && tx.date.isAfter(now.subtract(const Duration(days: 1)));
    }).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final logs = state.activity.take(60).toList();

    return AmbientScaffold(
      appBar: AppBar(
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(child: GlassIconButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop())),
        ),
        title: Text('Backup & data', style: context.texts.titleLarge),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 40 + context.bottomInset),
        children: [
          if (_busy) ...[
            GlassCard(
              radius: 20,
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2)),
                  const SizedBox(width: 12),
                  Text(_busyLabel, style: context.texts.titleSmall),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          GlassCard(
            radius: 26,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: MoneeColors.mint.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.cloud_upload_rounded, color: MoneeColors.mintDeep, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Export & share', style: context.texts.titleMedium),
                          Text(
                            '${state.transactions.length} transactions · ${state.accounts.length} accounts · ${state.goals.length} goals',
                            style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SoftButton(
                  label: 'Share full backup file (.json)',
                  icon: Icons.file_upload_rounded,
                  alignStart: true,
                  onPressed: () => _run('Preparing backup file…', _shareBackupFile),
                ),
                const SizedBox(height: 10),
                SoftButton(
                  label: 'Copy backup JSON to clipboard',
                  icon: Icons.copy_all_rounded,
                  alignStart: true,
                  onPressed: () => _run('Encoding backup…', _shareBackupText),
                ),
                const SizedBox(height: 10),
                SoftButton(
                  label: 'Share transactions as CSV',
                  icon: Icons.table_chart_rounded,
                  alignStart: true,
                  onPressed: () => _run('Building CSV…', _shareCsv),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassCard(
            radius: 26,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: MoneeColors.amber.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.settings_backup_restore_rounded, color: MoneeColors.amber, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Restore & import', style: context.texts.titleMedium),
                          Text('Bring your data back or load a bank CSV', style: context.texts.bodySmall?.copyWith(fontSize: 11.5)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SoftButton(
                  label: 'Restore from backup file',
                  icon: Icons.restore_rounded,
                  alignStart: true,
                  onPressed: () => _run('Opening file picker…', _restoreFromPicked),
                ),
                const SizedBox(height: 10),
                SoftButton(
                  label: 'Import transactions from CSV',
                  icon: Icons.file_download_rounded,
                  alignStart: true,
                  onPressed: () => _run('Opening file picker…', _importCsv),
                ),
                const SizedBox(height: 10),
                Text(
                  'CSV columns: date, title, amount, currency, account, category, type, note. Negative amounts are expenses.',
                  style: context.texts.bodySmall?.copyWith(fontSize: 11.5, height: 1.4),
                ),
              ],
            ),
          ),

          SectionHeader(
            title: 'Recurring & upcoming',
            subtitle: upcoming.isEmpty ? 'Nothing scheduled' : '${upcoming.length} item${upcoming.length == 1 ? '' : 's'} on your radar',
          ),
          if (upcoming.isEmpty)
            GlassCard(
              radius: 22,
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Icon(Icons.event_available_rounded, size: 22, color: context.colors.onSurfaceVariant),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No unpaid or repeating transactions yet. Create an Upcoming, Subscription or Recurring transaction to see it here.',
                      style: context.texts.bodySmall,
                    ),
                  ),
                ],
              ),
            )
          else
            GlassCard(
              radius: 24,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < upcoming.length.clamp(0, 12).toInt(); i++) ...[
                    TransactionTile(
                      tx: upcoming[i],
                      showDate: true,
                      onTap: () {
                        Haptics.tap();
                        Navigator.of(context).push(
                          RecedePageRoute<void>(builder: (_) => TransactionDetailScreen(txId: upcoming[i].id)),
                        );
                      },
                    ),
                    if (i != upcoming.length.clamp(0, 12).toInt() - 1)
                      Padding(
                        padding: const EdgeInsets.only(left: 68, right: 12),
                        child: Divider(color: context.colors.outline.withValues(alpha: 0.18)),
                      ),
                  ],
                ],
              ),
            ),

          SectionHeader(
            title: 'Activity log',
            subtitle: logs.isEmpty ? 'Changes you make will be listed here' : 'Your last ${logs.length} changes',
            actionLabel: logs.isEmpty ? null : 'Clear',
            onAction: () async {
              final ok = await showConfirmDialog(
                context,
                title: 'Clear activity log?',
                message: 'This only removes the history list. Your accounts and transactions are not affected.',
                confirmLabel: 'Clear log',
              );
              if (ok) await state.clearActivity();
            },
          ),
          if (logs.isEmpty)
            GlassCard(
              radius: 22,
              padding: const EdgeInsets.all(18),
              child: Text('No activity recorded yet.', style: context.texts.bodySmall),
            )
          else
            GlassCard(
              radius: 24,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  for (var i = 0; i < logs.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: _logColor(logs[i].action).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(_logIcon(logs[i].action), size: 17, color: _logColor(logs[i].action)),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(logs[i].message, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.texts.bodyMedium?.copyWith(fontSize: 13, color: context.colors.onSurface)),
                                const SizedBox(height: 2),
                                Text(
                                  '${state.formatDate(logs[i].timestamp)} · ${state.formatTime(logs[i].timestamp)}',
                                  style: context.texts.bodySmall?.copyWith(fontSize: 10.5),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (i != logs.length - 1) Divider(color: context.colors.outline.withValues(alpha: 0.14), height: 1),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  IconData _logIcon(String action) {
    switch (action) {
      case 'create':
        return Icons.add_circle_rounded;
      case 'delete':
        return Icons.delete_rounded;
      default:
        return Icons.edit_rounded;
    }
  }

  Color _logColor(String action) {
    switch (action) {
      case 'create':
        return MoneeColors.mintDeep;
      case 'delete':
        return MoneeColors.coral;
      default:
        return MoneeColors.sky;
    }
  }
}
