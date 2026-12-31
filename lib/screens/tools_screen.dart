import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/currency.dart';
import '../theme/ambient_background.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

class ToolsScreen extends StatefulWidget {
  const ToolsScreen({super.key});

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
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
        title: Text('Money tools', style: context.texts.titleLarge),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: GlassCard(
              radius: 18,
              padding: const EdgeInsets.all(4),
              child: TabBar(
                controller: _tabs,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  gradient: MoneeColors.primaryGradient(context.colors.primary.toARGB32()),
                  borderRadius: BorderRadius.circular(14),
                ),
                labelColor: Colors.white,
                unselectedLabelColor: context.colors.onSurfaceVariant,
                labelStyle: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 13),
                unselectedLabelStyle: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w600, fontSize: 13),
                tabs: const [
                  Tab(height: 40, text: 'Converter'),
                  Tab(height: 40, text: 'Loan / EMI'),
                  Tab(height: 40, text: 'Compound'),
                  Tab(height: 40, text: 'Split bill'),
                ],
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: const [
                _ConverterTool(),
                _LoanTool(),
                _CompoundTool(),
                _SplitTool(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final Widget child;
  const _ToolCard({required this.title, required this.icon, required this.color, required this.child});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 26,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(13)),
                child: Icon(icon, size: 19, color: color),
              ),
              const SizedBox(width: 11),
              Text(title, style: context.texts.titleMedium),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  final String label;
  final String value;
  final bool emphasize;
  final Color? color;
  const _ResultRow({required this.label, required this.value, this.emphasize = false, this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: context.texts.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant))),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: (emphasize ? context.texts.titleLarge : context.texts.titleSmall)?.copyWith(
                fontFamily: 'Sora',
                fontWeight: FontWeight.w800,
                color: color ?? (emphasize ? context.colors.primary : context.colors.onSurface),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _resultCard(BuildContext context, List<Widget> children) {
  return Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: context.softSurface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: context.colors.primary.withValues(alpha: 0.20)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}

String _fmt(double value, [int decimals = 2]) {
  final fixed = value.toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final integer = parts[0];
  final negative = integer.startsWith('-');
  final digits = negative ? integer.substring(1) : integer;
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return '${negative ? '-' : ''}$buffer${parts.length > 1 ? '.${parts[1]}' : ''}';
}

class _CurrencyDropdown extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const _CurrencyDropdown({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: context.softSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.colors.outline.withValues(alpha: 0.4)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          borderRadius: BorderRadius.circular(18),
          dropdownColor: context.isDark ? const Color(0xFF121A2C) : Colors.white,
          items: [
            for (final c in kCurrencies)
              DropdownMenuItem(value: c.code, child: Text('${c.code} · ${c.symbol}', style: context.texts.labelLarge)),
          ],
          onChanged: (next) {
            if (next != null) onChanged(next);
          },
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Currency converter
// -----------------------------------------------------------------------------

class _ConverterTool extends StatefulWidget {
  const _ConverterTool();

  @override
  State<_ConverterTool> createState() => _ConverterToolState();
}

class _ConverterToolState extends State<_ConverterTool> {
  final _amountController = TextEditingController(text: '100');
  String _from = 'USD';
  String _to = 'EUR';
  bool _refreshing = false;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _refresh(AppState state) async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    final ok = await state.refreshRates();
    if (!mounted) return;
    setState(() => _refreshing = false);
    Haptics.tap();
    showMoneeSnack(context, ok ? 'Exchange rates updated' : 'Could not reach the rate service — using saved rates', error: !ok);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final amount = double.tryParse(_amountController.text.replaceAll(',', '').trim()) ?? 0;
    final converted = state.convert(amount, _from, _to);
    final rate = state.convert(1, _from, _to);
    final updated = state.settings.ratesUpdated;
    return ListView(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 40 + context.bottomInset),
      children: [
        _ToolCard(
          title: 'Convert any currency',
          icon: Icons.currency_exchange_rounded,
          color: MoneeColors.sky,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MoneeTextField(
                controller: _amountController,
                label: 'Amount',
                icon: Icons.payments_rounded,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(left: 4, bottom: 6),
                          child: Text('FROM', style: context.texts.labelSmall?.copyWith(fontSize: 10)),
                        ),
                        _CurrencyDropdown(value: _from, onChanged: (v) => setState(() => _from = v)),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 20, 8, 0),
                    child: GlassIconButton(
                      icon: Icons.swap_horiz_rounded,
                      size: 42,
                      onTap: () {
                        Haptics.tap();
                        setState(() {
                          final tmp = _from;
                          _from = _to;
                          _to = tmp;
                        });
                      },
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(left: 4, bottom: 6),
                          child: Text('TO', style: context.texts.labelSmall?.copyWith(fontSize: 10)),
                        ),
                        _CurrencyDropdown(value: _to, onChanged: (v) => setState(() => _to = v)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _resultCard(context, [
                Text('CONVERTED AMOUNT', style: context.texts.labelSmall?.copyWith(fontSize: 10, letterSpacing: 0.9)),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${currencySymbol(_to)} ${_fmt(converted, converted >= 1000 ? 2 : 4)}',
                    style: context.texts.displaySmall?.copyWith(fontFamily: 'Sora', color: context.colors.primary, fontSize: 32),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '1 $_from = ${_fmt(rate, 4)} $_to',
                  style: context.texts.bodySmall?.copyWith(fontSize: 12),
                ),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          radius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.cloud_done_rounded, size: 18, color: context.colors.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      updated == null
                          ? 'Using built-in fallback rates. Refresh to fetch live rates.'
                          : 'Rates updated ${updated.replaceFirst('T', ' ').substring(0, math.min(16, updated.length))}',
                      style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                    ),
                  ),
                  TextButton(
                    onPressed: _refreshing ? null : () => _refresh(state),
                    child: Text(_refreshing ? 'Refreshing…' : 'Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Rates are stored on your device and also power multi-currency accounts and transfers inside Monee.',
                style: context.texts.bodySmall?.copyWith(fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Loan / EMI
// -----------------------------------------------------------------------------

class _LoanTool extends StatefulWidget {
  const _LoanTool();

  @override
  State<_LoanTool> createState() => _LoanToolState();
}

class _LoanToolState extends State<_LoanTool> {
  final _principal = TextEditingController(text: '250000');
  final _rate = TextEditingController(text: '9.5');
  final _tenure = TextEditingController(text: '60');

  @override
  void dispose() {
    _principal.dispose();
    _rate.dispose();
    _tenure.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final currency = state.settings.baseCurrency;
    final p = double.tryParse(_principal.text.replaceAll(',', '').trim()) ?? 0;
    final annual = double.tryParse(_rate.text.trim()) ?? 0;
    final n = int.tryParse(_tenure.text.trim()) ?? 0;
    final r = annual / 12 / 100;
    double emi = 0;
    if (p > 0 && n > 0) {
      emi = r == 0 ? p / n : p * r * math.pow(1 + r, n) / (math.pow(1 + r, n) - 1);
    }
    final total = emi * n;
    final interest = total - p;
    final interestShare = total > 0 ? interest / total : 0.0;
    return ListView(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 40 + context.bottomInset),
      children: [
        _ToolCard(
          title: 'Loan / EMI calculator',
          icon: Icons.request_quote_rounded,
          color: MoneeColors.indigo,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MoneeTextField(
                controller: _principal,
                label: 'Loan amount ($currency)',
                icon: Icons.payments_rounded,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: MoneeTextField(
                      controller: _rate,
                      label: 'Annual interest %',
                      icon: Icons.percent_rounded,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MoneeTextField(
                      controller: _tenure,
                      label: 'Tenure (months)',
                      icon: Icons.calendar_month_rounded,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _resultCard(context, [
                Text('MONTHLY PAYMENT', style: context.texts.labelSmall?.copyWith(fontSize: 10, letterSpacing: 0.9)),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    state.money(emi, currency: currency),
                    style: context.texts.displaySmall?.copyWith(fontFamily: 'Sora', color: context.colors.primary, fontSize: 32),
                  ),
                ),
                const SizedBox(height: 12),
                _ResultRow(label: 'Principal', value: state.money(p, currency: currency)),
                _ResultRow(label: 'Total interest', value: state.money(interest, currency: currency), color: MoneeColors.coral),
                _ResultRow(label: 'Total payable', value: state.money(total, currency: currency), emphasize: true),
                const SizedBox(height: 8),
                MoneeLiteBar(value: interestShare),
                const SizedBox(height: 6),
                Text(
                  '${(interestShare * 100).clamp(0, 100).round()}% of your payments goes to interest, ${100 - (interestShare * 100).clamp(0, 100).round()}% to principal.',
                  style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                ),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          radius: 22,
          padding: const EdgeInsets.all(16),
          child: Text(
            'Formula: EMI = P × r × (1 + r)ⁿ ÷ ((1 + r)ⁿ − 1), where r is the monthly rate and n the number of months. A 0% rate simply divides the principal by the tenure.',
            style: context.texts.bodySmall?.copyWith(fontSize: 11.5, height: 1.45),
          ),
        ),
      ],
    );
  }
}

class MoneeLiteBar extends StatelessWidget {
  final double value;
  const MoneeLiteBar({super.key, required this.value});

  @override
  Widget build(BuildContext context) {
    final v = value.isFinite ? value.clamp(0.0, 1.0).toDouble() : 0.0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(
        height: 9,
        child: Row(
          children: [
            Expanded(flex: math.max(1, (v * 1000).round()), child: const ColoredBox(color: MoneeColors.coral)),
            Expanded(flex: math.max(1, ((1 - v) * 1000).round()), child: const ColoredBox(color: MoneeColors.mint)),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Compound interest
// -----------------------------------------------------------------------------

class _CompoundTool extends StatefulWidget {
  const _CompoundTool();

  @override
  State<_CompoundTool> createState() => _CompoundToolState();
}

class _CompoundToolState extends State<_CompoundTool> {
  final _principal = TextEditingController(text: '10000');
  final _monthly = TextEditingController(text: '200');
  final _rate = TextEditingController(text: '8');
  final _years = TextEditingController(text: '10');
  int _compounds = 12;

  @override
  void dispose() {
    _principal.dispose();
    _monthly.dispose();
    _rate.dispose();
    _years.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final currency = state.settings.baseCurrency;
    final p = double.tryParse(_principal.text.replaceAll(',', '').trim()) ?? 0;
    final monthly = double.tryParse(_monthly.text.replaceAll(',', '').trim()) ?? 0;
    final annual = double.tryParse(_rate.text.trim()) ?? 0;
    final years = double.tryParse(_years.text.trim()) ?? 0;
    final n = _compounds;
    final r = annual / 100;
    final periods = (years * n).round();
    final ratePerPeriod = n == 0 ? 0.0 : r / n;
    final growth = periods > 0 ? math.pow(1 + ratePerPeriod, periods).toDouble() : 1.0;
    final principalFuture = p * growth;
    // Contributions made monthly, compounded at the same frequency.
    final contributions = monthly * 12 * years;
    double contributionFuture = 0;
    if (monthly > 0 && years > 0) {
      if (r == 0) {
        contributionFuture = contributions;
      } else {
        final monthlyRate = r / 12;
        final months = (years * 12).round();
        contributionFuture = monthly * (math.pow(1 + monthlyRate, months) - 1) / monthlyRate;
      }
    }
    final total = principalFuture + contributionFuture;
    final invested = p + contributions;
    final interest = total - invested;
    return ListView(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 40 + context.bottomInset),
      children: [
        _ToolCard(
          title: 'Compound growth',
          icon: Icons.trending_up_rounded,
          color: MoneeColors.mintDeep,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: MoneeTextField(
                      controller: _principal,
                      label: 'Starting amount',
                      icon: Icons.savings_rounded,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MoneeTextField(
                      controller: _monthly,
                      label: 'Monthly addition',
                      icon: Icons.add_card_rounded,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: MoneeTextField(
                      controller: _rate,
                      label: 'Annual return %',
                      icon: Icons.percent_rounded,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MoneeTextField(
                      controller: _years,
                      label: 'Years',
                      icon: Icons.hourglass_bottom_rounded,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const FormSectionLabel('Compounding frequency'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in const {365: 'Daily', 12: 'Monthly', 4: 'Quarterly', 1: 'Yearly'}.entries)
                    ChoicePill(
                      label: entry.value,
                      selected: _compounds == entry.key,
                      onTap: () => setState(() => _compounds = entry.key),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _resultCard(context, [
                Text('FUTURE VALUE', style: context.texts.labelSmall?.copyWith(fontSize: 10, letterSpacing: 0.9)),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    state.money(total, currency: currency),
                    style: context.texts.displaySmall?.copyWith(fontFamily: 'Sora', color: context.colors.primary, fontSize: 32),
                  ),
                ),
                const SizedBox(height: 12),
                _ResultRow(label: 'Total contributed', value: state.money(invested, currency: currency)),
                _ResultRow(label: 'Interest earned', value: state.money(interest, currency: currency), color: MoneeColors.mintDeep),
                _ResultRow(label: 'Growth', value: invested > 0 ? '${((interest / invested) * 100).toStringAsFixed(1)}%' : '0%', emphasize: true),
                const SizedBox(height: 8),
                MoneeLiteBar(value: total > 0 ? interest / total : 0),
                const SizedBox(height: 6),
                Text(
                  total > 0
                      ? '${((interest / total) * 100).clamp(0, 100).round()}% of the final balance comes from compound growth.'
                      : 'Enter an amount and a time horizon to see growth.',
                  style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                ),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          radius: 22,
          padding: const EdgeInsets.all(16),
          child: Text(
            'Starting money compounds at the selected frequency. Monthly additions are compounded monthly at the same annual rate. Results are estimates, not financial advice.',
            style: context.texts.bodySmall?.copyWith(fontSize: 11.5, height: 1.45),
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Bill splitter
// -----------------------------------------------------------------------------

class _SplitTool extends StatefulWidget {
  const _SplitTool();

  @override
  State<_SplitTool> createState() => _SplitToolState();
}

class _SplitToolState extends State<_SplitTool> {
  final _bill = TextEditingController(text: '120');
  final _tip = TextEditingController(text: '10');
  int _people = 2;
  bool _roundUp = false;

  @override
  void dispose() {
    _bill.dispose();
    _tip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final currency = state.settings.baseCurrency;
    final bill = double.tryParse(_bill.text.replaceAll(',', '').trim()) ?? 0;
    final tipPercent = double.tryParse(_tip.text.trim()) ?? 0;
    final tip = bill * tipPercent / 100;
    final total = bill + tip;
    final people = _people < 1 ? 1 : _people;
    var perPerson = total / people;
    if (_roundUp) perPerson = (perPerson * 100).ceil() / 100;
    final collected = perPerson * people;
    final extra = collected - total;

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 40 + context.bottomInset),
      children: [
        _ToolCard(
          title: 'Split a bill',
          icon: Icons.groups_rounded,
          color: MoneeColors.pink,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: MoneeTextField(
                      controller: _bill,
                      label: 'Bill amount',
                      icon: Icons.receipt_long_rounded,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: MoneeTextField(
                      controller: _tip,
                      label: 'Tip %',
                      icon: Icons.percent_rounded,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text('People', style: context.texts.titleSmall),
                  const Spacer(),
                  GlassIconButton(
                    icon: Icons.remove_rounded,
                    size: 38,
                    iconSize: 18,
                    onTap: _people > 1 ? () => setState(() => _people--) : null,
                  ),
                  SizedBox(
                    width: 46,
                    child: Text('$_people', textAlign: TextAlign.center, style: context.texts.titleLarge?.copyWith(fontFamily: 'Sora')),
                  ),
                  GlassIconButton(
                    icon: Icons.add_rounded,
                    size: 38,
                    iconSize: 18,
                    onTap: _people < 99 ? () => setState(() => _people++) : null,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final pct in const [0, 5, 10, 15, 20])
                    ChoicePill(
                      label: '$pct%',
                      selected: tipPercent == pct,
                      onTap: () => setState(() => _tip.text = '$pct'),
                    ),
                ],
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text('Round each share up to the cent', style: context.texts.titleSmall),
                value: _roundUp,
                onChanged: (v) {
                  Haptics.tap();
                  setState(() => _roundUp = v);
                },
              ),
              _resultCard(context, [
                Text('EACH PERSON PAYS', style: context.texts.labelSmall?.copyWith(fontSize: 10, letterSpacing: 0.9)),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    state.money(perPerson, currency: currency),
                    style: context.texts.displaySmall?.copyWith(fontFamily: 'Sora', color: context.colors.primary, fontSize: 32),
                  ),
                ),
                const SizedBox(height: 12),
                _ResultRow(label: 'Bill', value: state.money(bill, currency: currency)),
                _ResultRow(label: 'Tip ($tipPercent%)', value: state.money(tip, currency: currency)),
                _ResultRow(label: 'Total', value: state.money(total, currency: currency), emphasize: true),
                if (_roundUp && extra > 0.004)
                  _ResultRow(label: 'Extra from rounding', value: state.money(extra, currency: currency), color: MoneeColors.amber),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          radius: 22,
          padding: const EdgeInsets.all(16),
          child: Text(
            'Tip: after splitting, record your own share as an expense in Monee so your budgets stay accurate.',
            style: context.texts.bodySmall?.copyWith(fontSize: 11.5, height: 1.45),
          ),
        ),
      ],
    );
  }
}
