import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/currency.dart';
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
  bool _showSetup = false;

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

  Future<void> _startDemo() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await context.read<AppState>().loadDemoData();
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        Haptics.error();
        showMoneeSnack(context, 'Could not load demo data', error: true);
      }
    }
  }

  void _next() {
    if (_page < _pages.length - 1) {
      _controller.nextPage(duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
    } else {
      setState(() => _showSetup = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_showSetup && !_busy) setState(() => _showSetup = false);
      },
      child: _showSetup
          ? _OnboardingSetup(
              onBack: () {
                if (!_busy) setState(() => _showSetup = false);
              },
            )
          : _buildIntro(context),
    );
  }

  Widget _buildIntro(BuildContext context) {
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
                  Flexible(child: Text('Monee', style: context.texts.headlineSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  const Spacer(),
                  TextButton(
                    onPressed: _busy ? null : () => setState(() => _showSetup = true),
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
                    onPressed: _busy ? null : _startDemo,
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

class _OnboardingSetup extends StatefulWidget {
  final VoidCallback onBack;
  const _OnboardingSetup({required this.onBack});

  @override
  State<_OnboardingSetup> createState() => _OnboardingSetupState();
}

class _OnboardingSetupState extends State<_OnboardingSetup> {
  static const _presets = [
    (label: 'Cash', icon: 'wallet', color: 0xFF0B7F6B, name: 'Cash'),
    (label: 'Bank', icon: 'bank', color: 0xFF4C8FBF, name: 'Bank account'),
    (label: 'Card', icon: 'card', color: 0xFF6E79D6, name: 'Card'),
    (label: 'Wallet', icon: 'money', color: 0xFFD49A3F, name: 'Wallet'),
  ];

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _accountController = TextEditingController(text: 'Cash');
  final TextEditingController _balanceController = TextEditingController();
  String _currency = 'USD';
  int _preset = 0;
  bool _accountEdited = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    final savedCurrency = state.settings.baseCurrency;
    _currency = kCurrencies.any((c) => c.code == savedCurrency) ? savedCurrency : 'USD';
    _nameController.text = state.settings.name;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _accountController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  Future<void> _pickCurrency() async {
    final chosen = await showGlassSheet<String>(context, (sheetContext) {
      var query = '';
      return StatefulBuilder(
        builder: (sheetContext, setSheet) {
          final q = query.trim().toLowerCase();
          final list = kCurrencies
              .where((c) => q.isEmpty || c.code.toLowerCase().contains(q) || c.name.toLowerCase().contains(q))
              .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetHeader(
                title: 'Base currency',
                subtitle: 'Balances, budgets and insights are shown in this currency.',
              ),
              TextField(
                onChanged: (value) => setSheet(() => query = value),
                textInputAction: TextInputAction.search,
                style: sheetContext.texts.bodyLarge,
                decoration: const InputDecoration(
                  hintText: 'Search currency',
                  prefixIcon: Icon(Icons.search_rounded, size: 20),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    'No currency matches "$query".',
                    textAlign: TextAlign.center,
                    style: sheetContext.texts.bodySmall,
                  ),
                ),
              for (final c in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: _CurrencyOption(
                    code: c.code,
                    name: c.name,
                    symbol: c.symbol,
                    selected: c.code == _currency,
                    onTap: () => Navigator.of(sheetContext).pop(c.code),
                  ),
                ),
            ],
          );
        },
      );
    });
    if (chosen != null && mounted) {
      Haptics.tap();
      setState(() => _currency = chosen);
    }
  }

  Future<void> _finish() async {
    if (_busy) return;
    final state = context.read<AppState>();
    final balance = double.tryParse(_balanceController.text.replaceAll(',', '').trim()) ?? 0;
    final preset = _presets[_preset];
    final accountName = _accountController.text.trim().isEmpty ? preset.name : _accountController.text;
    setState(() => _busy = true);
    try {
      await state.completeOnboarding(
        name: _nameController.text,
        baseCurrency: _currency,
        accountName: accountName,
        accountIcon: preset.icon,
        accountColor: preset.color,
        initialBalance: balance,
      );
      Haptics.success();
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        Haptics.error();
        showMoneeSnack(context, 'Could not finish setup. Try again.', error: true);
      }
    }
  }

  Future<void> _exploreDemo() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await context.read<AppState>().loadDemoData();
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        Haptics.error();
        showMoneeSnack(context, 'Could not load demo data', error: true);
      }
    }
  }

  void _selectPreset(int index) {
    Haptics.tap();
    setState(() {
      _preset = index;
      if (!_accountEdited) _accountController.text = _presets[index].name;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AmbientScaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 20, 0),
              child: Row(
                children: [
                  GlassIconButton(
                    icon: Icons.arrow_back_rounded,
                    size: 40,
                    iconSize: 20,
                    onTap: _busy ? null : widget.onBack,
                  ),
                  const SizedBox(width: 10),
                  const MoneeLogo(size: 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('Monee', style: context.texts.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 20),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  Text(
                    'Set up your ledger',
                    style: context.texts.displaySmall?.copyWith(fontSize: 30, height: 1.15),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'A few details so Monee starts with your numbers instead of empty defaults.',
                    style: context.texts.bodyMedium?.copyWith(
                      color: context.colors.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  GlassCard(
                    radius: Radii.xl,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Your name', style: context.texts.titleSmall),
                        const SizedBox(height: 4),
                        Text(
                          'Shown on your home screen. You can leave it blank.',
                          style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                        ),
                        const SizedBox(height: 12),
                        MoneeTextField(
                          controller: _nameController,
                          label: 'Name',
                          hint: 'e.g. Alex',
                          icon: Icons.person_outline_rounded,
                          textInputAction: TextInputAction.next,
                          textCapitalization: TextCapitalization.words,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  GlassCard(
                    radius: Radii.xl,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    onTap: _busy ? null : _pickCurrency,
                    child: Row(
                      children: [
                        Icon(Icons.language_rounded, size: 20, color: context.colors.onSurfaceVariant),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Base currency',
                                style: context.texts.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$_currency · ${currencyName(_currency)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.texts.titleSmall,
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, size: 18, color: context.colors.onSurfaceVariant.withValues(alpha: 0.7)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  GlassCard(
                    radius: Radii.xl,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('First account', style: context.texts.titleSmall),
                        const SizedBox(height: 4),
                        Text(
                          'Created with your starting balance so you can add transactions right away.',
                          style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var i = 0; i < _presets.length; i++)
                              ChoicePill(
                                label: _presets[i].label,
                                icon: iconFor(_presets[i].icon),
                                selected: _preset == i,
                                onTap: () => _selectPreset(i),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        MoneeTextField(
                          controller: _accountController,
                          label: 'Account name',
                          hint: 'e.g. Main bank',
                          icon: Icons.account_balance_wallet_outlined,
                          textInputAction: TextInputAction.next,
                          textCapitalization: TextCapitalization.words,
                          onChanged: (_) => _accountEdited = true,
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _balanceController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,-]')),
                          ],
                          style: context.texts.bodyLarge,
                          decoration: InputDecoration(
                            labelText: 'Current balance',
                            hintText: '0.00',
                            prefixText: '${currencySymbol(_currency)} ',
                            prefixIcon: const Icon(Icons.payments_outlined, size: 20),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'You can add more accounts, budgets and goals any time from More.',
                          style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Column(
                children: [
                  GradientButton(
                    label: 'Start using Monee',
                    icon: Icons.arrow_forward_rounded,
                    loading: _busy,
                    onPressed: _finish,
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _busy ? null : _exploreDemo,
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

class _CurrencyOption extends StatelessWidget {
  final String code;
  final String name;
  final String symbol;
  final bool selected;
  final VoidCallback onTap;

  const _CurrencyOption({
    required this.code,
    required this.name,
    required this.symbol,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tint = context.colors.primary;
    return Material(
      color: selected ? tint.withValues(alpha: context.isDark ? 0.16 : 0.09) : context.softSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        side: BorderSide(color: selected ? tint.withValues(alpha: 0.45) : context.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Haptics.tap();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.mutedSurface,
                  borderRadius: BorderRadius.circular(Radii.sm),
                ),
                child: Text(
                  symbol,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: context.texts.labelMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '$code · $name',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.texts.labelMedium?.copyWith(
                    color: context.colors.onSurface,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
              ),
              if (selected)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Icon(Icons.check_circle_rounded, size: 19, color: tint),
                ),
            ],
          ),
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
                          fontFamily: 'Manrope',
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
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          color: Color(0xFF7EE6CC),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'USD',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        color: Colors.white.withValues(alpha: 0.5),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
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
