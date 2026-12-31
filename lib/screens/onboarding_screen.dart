import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../theme/ambient_background.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';
import '../widgets/rolling_number.dart';
import '../widgets/ui.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _page = 0;
  bool _busy = false;

  static const _pages = [
    (
      title: 'See where your\nmoney goes',
      body: 'Track spending, income and transfers across every wallet and currency in one private ledger.',
    ),
    (
      title: 'Plan a month,\nwatch it live',
      body: 'Set weekly, monthly or yearly limits by category and see progress before you overspend.',
    ),
    (
      title: 'Goals, receipts\nand clear charts',
      body: 'Attach receipt photos, grow savings goals, split bills and read charts built from your own numbers.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _start({required bool demo}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final state = context.read<AppState>();
    try {
      if (demo) {
        await state.loadDemoData();
      } else {
        await state.seedDefaults();
        await state.updateSettings(state.settings.copyWith(onboardingDone: true, demoMode: false));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _next() {
    if (_page < _pages.length - 1) {
      _controller.nextPage(duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
    } else {
      _start(demo: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _page == _pages.length - 1;
    return AmbientBackground(
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 16, 0),
              child: Row(
                children: [
                  const MoneeLogo(size: 40),
                  const SizedBox(width: 12),
                  Text('Monee', style: context.texts.headlineSmall),
                  const Spacer(),
                  TextButton(
                    onPressed: _busy ? null : () => _start(demo: false),
                    child: Text('Skip', style: context.texts.labelLarge?.copyWith(color: context.colors.onSurfaceVariant)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (index) {
                  Haptics.tap();
                  setState(() => _page = index);
                },
                itemBuilder: (context, index) {
                  final page = _pages[index];
                  return Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: SizedBox(
                                width: 340,
                                height: 314,
                                child: switch (index) {
                                  0 => const _BalancePreview(),
                                  1 => const _BudgetPreview(),
                                  _ => const _InsightPreview(),
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 8, 28, 8),
                        child: Column(
                          children: [
                            Text(
                              page.title,
                              textAlign: TextAlign.center,
                              style: context.texts.displaySmall?.copyWith(fontSize: 30, height: 1.15),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              page.body,
                              textAlign: TextAlign.center,
                              style: context.texts.bodyMedium?.copyWith(
                                color: context.colors.onSurfaceVariant,
                                height: 1.55,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _pages.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _page ? 24 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i == _page
                                ? context.colors.primary
                                : context.colors.onSurfaceVariant.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(Radii.pill),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  GradientButton(
                    label: isLast ? 'Get started' : 'Continue',
                    icon: Icons.arrow_forward_rounded,
                    loading: _busy,
                    onPressed: _next,
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _busy ? null : () => _start(demo: true),
                    child: Text(
                      'Explore with demo data',
                      style: context.texts.labelLarge?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _FloatChip({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(label, style: context.texts.labelMedium?.copyWith(color: context.colors.onSurface)),
        ],
      ),
    );
  }
}

class _BalancePreview extends StatelessWidget {
  const _BalancePreview();

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: 12,
          left: 0,
          right: 0,
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: MoneeColors.heroInk,
              borderRadius: BorderRadius.circular(Radii.xl),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Total balance',
                        style: TextStyle(
                          color: Color(0xB3F5F3EE),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Icon(Icons.visibility_outlined, color: Color(0x80F5F3EE), size: 18),
                  ],
                ),
                const SizedBox(height: 10),
                const RollingNumber(
                  value: 12842.6,
                  formatter: _usd,
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 34,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.6,
                    color: MoneeColors.heroInkText,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.trending_up_rounded, color: Color(0xFF7EE6CC), size: 16),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'Spending 8% lower than last month',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Color(0xFF7EE6CC), fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('USD', style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12, fontWeight: FontWeight.w500)),
                  ],
                ),
                const SizedBox(height: 14),
                const Sparkline(
                  values: [18, 24, 21, 30, 27, 38, 34, 43, 41, 52, 48, 60],
                  color: Color(0xFF7EE6CC),
                  height: 64,
                  strokeWidth: 2,
                ),
              ],
            ),
          ),
        ),
        const Positioned(
          top: 218,
          left: 8,
          child: _FloatChip(icon: Icons.shopping_bag_rounded, label: 'Whole Foods  -\$64.27', color: MoneeColors.pink),
        ),
        const Positioned(
          top: 264,
          right: 4,
          child: _FloatChip(icon: Icons.work_rounded, label: 'Salary  +\$3,200', color: MoneeColors.mint),
        ),
      ],
    );
  }
}

String _usd(double v) => '\$${v.toStringAsFixed(2).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}';

class _BudgetPreview extends StatelessWidget {
  const _BudgetPreview();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: 8,
          left: 10,
          right: 10,
          child: GlassCard(
            radius: 28,
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: MoneeColors.mint.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(Icons.checklist_rounded, color: MoneeColors.mint, size: 21),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Monthly Essentials', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.texts.titleMedium),
                          Text('December · 11 days left', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.texts.bodySmall),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Text('72%', style: context.texts.titleMedium?.copyWith(color: MoneeColors.mintDeep)),
                  ],
                ),
                const SizedBox(height: 18),
                const MoneeProgressBar(
                  value: 0.72,
                  color: MoneeColors.mint,
                  height: 8,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text('\$1,584 spent', style: context.texts.bodySmall),
                    const Spacer(),
                    Text('\$616 left', style: context.texts.labelMedium?.copyWith(color: MoneeColors.mintDeep)),
                  ],
                ),
                const SizedBox(height: 18),
                _budgetRow(context, 'Food & Dining', '\$438 / \$520', 0.84, const Color(0xFFF59E0B)),
                const SizedBox(height: 12),
                _budgetRow(context, 'Groceries', '\$362 / \$480', 0.75, const Color(0xFF34D399)),
                const SizedBox(height: 12),
                _budgetRow(context, 'Transport', '\$240 / \$260', 0.92, const Color(0xFF60A5FA)),
              ],
            ),
          ),
        ),
        Positioned(
          top: 270,
          right: 2,
          child: GlassCard(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.notifications_none_rounded, color: MoneeColors.amber, size: 17),
                const SizedBox(width: 7),
                Text('Transport at 92%', style: context.texts.labelMedium?.copyWith(color: context.colors.onSurface)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _budgetRow(BuildContext context, String name, String value, double progress, Color color) {
    return Row(
      children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 9),
        SizedBox(width: 96, child: Text(name, style: context.texts.bodySmall?.copyWith(color: context.colors.onSurface, fontWeight: FontWeight.w700))),
        Expanded(child: MoneeProgressBar(value: progress, color: color, height: 6)),
        const SizedBox(width: 10),
        Text(value, style: context.texts.bodySmall?.copyWith(fontSize: 11)),
      ],
    );
  }
}

class _InsightPreview extends StatelessWidget {
  const _InsightPreview();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: 14,
          left: 4,
          child: GlassCard(
            radius: 26,
            padding: const EdgeInsets.all(18),
            child: SizedBox(
              width: 196,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Japan Trip', style: context.texts.titleMedium),
                  const SizedBox(height: 4),
                  Text('62% funded', style: context.texts.bodySmall),
                  const SizedBox(height: 12),
                  const Center(
                    child: MoneeRingProgress(
                      progress: 0.62,
                      size: 112,
                      strokeWidth: 10,
                      color: MoneeColors.pink,
                      child: Icon(Icons.flight_rounded, color: MoneeColors.pink, size: 28),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('\$1,984', style: context.texts.titleMedium),
                        Text(' / \$3,200', style: context.texts.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          right: 2,
          child: GlassCard(
            radius: 24,
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: 148,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Spending', style: context.texts.labelMedium),
                  const SizedBox(height: 8),
                  Text('\$2,148', style: context.texts.headlineMedium),
                  const SizedBox(height: 8),
                  const SpendingBarChart(
                    values: [22, 35, 18, 42, 30, 52, 28],
                    labels: ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
                    color: MoneeColors.indigo,
                    height: 76,
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 196,
          right: 2,
          child: GlassCard(
            radius: 22,
            padding: const EdgeInsets.all(14),
            child: SizedBox(
              width: 228,
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: context.mutedSurface,
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                    child: Icon(Icons.receipt_long_outlined, color: context.colors.onSurfaceVariant, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Receipt attached',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.texts.labelMedium?.copyWith(color: context.colors.onSurface),
                        ),
                        Text(
                          'Tap to open the photo',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.texts.bodySmall?.copyWith(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 266,
          left: 2,
          child: GlassCard(
            radius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.trending_up_rounded, color: MoneeColors.coral, size: 16),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      'Dining is up 18% vs last month',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.labelMedium?.copyWith(color: context.colors.onSurface),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
