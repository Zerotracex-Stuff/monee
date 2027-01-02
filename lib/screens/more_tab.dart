import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_version.dart';
import '../data/app_share.dart';
import '../data/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/recede_route.dart';
import '../widgets/ui.dart';
import '../widgets/update_sheet.dart';
import 'accounts_screen.dart';
import 'automation_screen.dart';
import 'categories_screen.dart';
import 'data_screen.dart';
import 'goals_screen.dart';
import 'scan_pay_flow.dart';
import 'settings_screen.dart';
import 'tools_screen.dart';

class MoreTab extends StatelessWidget {
  final ValueChanged<int>? onOpenTab;
  const MoreTab({super.key, this.onOpenTab});

  void _open(BuildContext context, Widget screen) {
    Haptics.tap();
    Navigator.of(context).push(RecedePageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.settings;
    final activeAccounts = state.accounts.where((a) => !a.archived).length;
    final customCategories = state.categories.where((c) => c.id != kTransferCategory).length;
    final activeGoals = state.goals.where((g) => !g.archived).length;
    final activeBudgets = state.budgets.where((b) => !b.archived).length;

    return ListView(
      padding: EdgeInsets.fromLTRB(20, context.topInset + 10, 20, kDockClearance + context.bottomInset + 28),
      children: [
        Text('More', style: context.texts.displaySmall),
        const SizedBox(height: 2),
        Text('Everything Monee can do', style: context.texts.bodySmall),
        const SizedBox(height: 18),

        // Profile / settings card
        GlassCard(
          radius: 28,
          padding: const EdgeInsets.all(18),
          onTap: () => _open(context, const SettingsScreen()),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: context.colors.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.person_outline_rounded, color: context.colors.onPrimary, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.name.trim().isEmpty ? 'Your profile' : s.name.trim(),
                      style: context.texts.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(Icons.language_rounded, size: 13, color: context.colors.onSurfaceVariant),
                        const SizedBox(width: 4),
                        Text('${s.baseCurrency} · ${state.transactions.length} transactions', style: context.texts.bodySmall?.copyWith(fontSize: 11.5)),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: context.colors.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(Radii.pill),
                ),
                child: Row(
                  children: [
                    Icon(Icons.settings_rounded, size: 14, color: context.colors.primary),
                    const SizedBox(width: 5),
                    Text('Settings', style: context.texts.labelSmall?.copyWith(color: context.colors.primary, fontWeight: FontWeight.w800, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (s.scanPayEnabled) ...[
          const SizedBox(height: 12),
          _WideTile(
            icon: Icons.qr_code_scanner_rounded,
            title: 'Scan & pay',
            subtitle: 'Scan a UPI QR, pay in any UPI app and record the expense',
            color: MoneeColors.mintDeep,
            onTap: () {
              Haptics.tap();
              runScanPayFlow(context);
            },
          ),
        ],
        const SizedBox(height: 16),

        // Quick numbers
        Row(
          children: [
            Expanded(child: _CountChip(icon: Icons.account_balance_wallet_rounded, label: 'Accounts', value: '$activeAccounts', color: MoneeColors.mintDeep)),
            const SizedBox(width: 10),
            Expanded(child: _CountChip(icon: Icons.donut_large_rounded, label: 'Budgets', value: '$activeBudgets', color: MoneeColors.sky)),
            const SizedBox(width: 10),
            Expanded(child: _CountChip(icon: Icons.flag_rounded, label: 'Goals', value: '$activeGoals', color: MoneeColors.indigo)),
          ],
        ),

        SectionHeader(title: 'Money setup', subtitle: 'Accounts, categories and the goals you are funding'),
        Row(
          children: [
            Expanded(
              child: _FeatureCard(
                icon: Icons.account_balance_wallet_rounded,
                title: 'Accounts',
                subtitle: '$activeAccounts active · multi-currency',
                color: MoneeColors.mintDeep,
                onTap: () => _open(context, const AccountsScreen()),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _FeatureCard(
                icon: Icons.category_rounded,
                title: 'Categories',
                subtitle: '$customCategories total · with subcategories',
                color: MoneeColors.coral,
                onTap: () => _open(context, const CategoriesScreen()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _FeatureCard(
                icon: Icons.flag_rounded,
                title: 'Goals',
                subtitle: '$activeGoals in progress · savings & loans',
                color: MoneeColors.indigo,
                onTap: () => _open(context, const GoalsScreen()),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _FeatureCard(
                icon: Icons.donut_large_rounded,
                title: 'Budgets',
                subtitle: '$activeBudgets active · limits & rollover',
                color: MoneeColors.sky,
                onTap: () {
                  Haptics.tap();
                  onOpenTab?.call(2);
                },
              ),
            ),
          ],
        ),

        SectionHeader(title: 'Power tools', subtitle: 'Automation, calculators and data ownership'),
        _WideTile(
          icon: Icons.auto_awesome_rounded,
          title: 'Automation',
          subtitle: 'Smart titles, one-tap templates and bank message parser',
          color: MoneeColors.amber,
          badge: '${state.smartTitles.length + state.templates.length + state.scannerTemplates.length}',
          onTap: () => _open(context, const AutomationScreen()),
        ),
        const SizedBox(height: 12),
        _WideTile(
          icon: Icons.calculate_rounded,
          title: 'Money tools',
          subtitle: 'Currency converter, loan EMI, compound interest & bill splitter',
          color: MoneeColors.sky,
          onTap: () => _open(context, const ToolsScreen()),
        ),
        const SizedBox(height: 12),
        _WideTile(
          icon: Icons.cloud_done_rounded,
          title: 'Backup & data',
          subtitle: 'Export, restore, CSV import, recurring bills and activity log',
          color: MoneeColors.mintDeep,
          onTap: () => _open(context, const DataScreen()),
        ),

        SectionHeader(title: 'App', subtitle: 'Make Monee feel like yours'),
        GlassCard(
          radius: 24,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              SettingTile(
                icon: Icons.palette_rounded,
                iconColor: context.colors.primary,
                title: 'Appearance & design',
                subtitle: 'Theme, accent colour, glass, ambient light and motion',
                onTap: () => _open(context, const SettingsScreen()),
              ),
              Divider(height: 1, indent: 60, color: context.colors.outline.withValues(alpha: 0.18)),
              SettingTile(
                icon: s.pinEnabled ? Icons.lock_rounded : Icons.lock_open_rounded,
                iconColor: s.pinEnabled ? MoneeColors.mintDeep : MoneeColors.amber,
                title: s.pinEnabled ? 'PIN lock is on' : 'PIN lock is off',
                subtitle: s.pinEnabled ? 'Your app is protected with a 4-digit PIN' : 'Add a 4-digit PIN for privacy',
                onTap: () => _open(context, const SettingsScreen()),
              ),
              Divider(height: 1, indent: 60, color: context.colors.outline.withValues(alpha: 0.18)),
              SettingTile(
                icon: state.hiddenAccountCount > 0 ? Icons.shield_rounded : Icons.visibility_off_rounded,
                iconColor: MoneeColors.indigo,
                title: 'Hidden savings',
                subtitle: state.hiddenAccountCount == 0
                    ? 'Hide accounts like secret money'
                    : '${state.hiddenAccountCount} hidden account${state.hiddenAccountCount == 1 ? '' : 's'} · ${state.secretsRevealed ? 'visible this session' : 'masked'}',
                onTap: () {
                  Haptics.tap();
                  manageHiddenSavings(context);
                },
              ),
              Divider(height: 1, indent: 60, color: context.colors.outline.withValues(alpha: 0.18)),
              SettingTile(
                icon: Icons.tune_rounded,
                iconColor: MoneeColors.indigo,
                title: 'Dashboard sections',
                subtitle: 'Choose which cards appear on your Home tab',
                onTap: () => _open(context, const SettingsScreen()),
              ),
              Divider(height: 1, indent: 60, color: context.colors.outline.withValues(alpha: 0.18)),
              SettingTile(
                key: const Key('more-share-app'),
                icon: Icons.share_rounded,
                iconColor: MoneeColors.mintDeep,
                title: 'Share Monee',
                subtitle: 'Send a short story about Scan & Pay and our website',
                onTap: () {
                  Haptics.tap();
                  shareMoneeApp(context);
                },
              ),
              Divider(height: 1, indent: 60, color: context.colors.outline.withValues(alpha: 0.18)),
              SettingTile(
                icon: Icons.system_update_rounded,
                iconColor: MoneeColors.mintDeep,
                title: 'Updates',
                subtitle: 'Check for a newer release and install it in place',
                onTap: () {
                  Haptics.tap();
                  showUpdateSheet(context);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Center(
          child: Column(
            children: [
              const MoneeLogo(size: 38),
              const SizedBox(height: 8),
              Text('Monee $kAppVersion', style: context.texts.labelMedium?.copyWith(color: context.colors.onSurfaceVariant)),
              const SizedBox(height: 2),
              Text('Private by design · your data stays on this device', style: context.texts.bodySmall?.copyWith(fontSize: 11)),
            ],
          ),
        ),
      ],
    );
  }
}

class _CountChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _CountChip({required this.icon, required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: context.texts.titleMedium?.copyWith(fontFamily: 'Sora', fontWeight: FontWeight.w800)),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.texts.bodySmall?.copyWith(fontSize: 10.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _FeatureCard({required this.icon, required this.title, required this.subtitle, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 24,
      padding: const EdgeInsets.all(15),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, size: 22, color: color),
          ),
          const SizedBox(height: 14),
          Text(title, style: context.texts.titleMedium),
          const SizedBox(height: 3),
          Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.texts.bodySmall?.copyWith(fontSize: 11.5, height: 1.3)),
          const SizedBox(height: 10),
          Row(
            children: [
              Text('Open', style: context.texts.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w800, fontSize: 11)),
              const SizedBox(width: 3),
              Icon(Icons.arrow_forward_rounded, size: 13, color: color),
            ],
          ),
        ],
      ),
    );
  }
}

class _WideTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final String? badge;
  final VoidCallback onTap;

  const _WideTile({required this.icon, required this.title, required this.subtitle, required this.color, this.badge, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 24,
      padding: const EdgeInsets.all(15),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, size: 24, color: color),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(title, style: context.texts.titleMedium),
                    if (badge != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(Radii.pill)),
                        child: Text(badge!, style: context.texts.labelSmall?.copyWith(fontSize: 10, color: color, fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(subtitle, style: context.texts.bodySmall?.copyWith(fontSize: 11.5, height: 1.3)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, color: context.colors.onSurfaceVariant),
        ],
      ),
    );
  }
}
