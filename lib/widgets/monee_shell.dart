import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../screens/activity_tab.dart';
import '../screens/budgets_tab.dart';
import '../screens/home_tab.dart';
import '../screens/insights_tab.dart';
import '../screens/more_tab.dart';
import '../screens/transaction_editor.dart';
import '../theme/ambient_background.dart';
import '../theme/app_theme.dart';
import 'recede_route.dart';

class MoneeShell extends StatefulWidget {
  const MoneeShell({super.key});

  @override
  State<MoneeShell> createState() => _MoneeShellState();
}

class _MoneeShellState extends State<MoneeShell>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  int _index = 0;
  DateTime? _pausedAt;

  /// Unbounded controller driven by a spring simulation for the sliding pill.
  late final AnimationController _pill;
  late final AnimationController _tabController;
  late final Animation<double> _tabFade;
  late final Animation<Offset> _tabSlide;

  static const _destinations = [
    (icon: Icons.dashboard_rounded, label: 'Home'),
    (icon: Icons.receipt_long_rounded, label: 'Activity'),
    (icon: Icons.donut_large_rounded, label: 'Budgets'),
    (icon: Icons.insights_rounded, label: 'Insights'),
    (icon: Icons.grid_view_rounded, label: 'More'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pill = AnimationController.unbounded(vsync: this, value: 0);
    _tabController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
      value: 1,
    );
    _tabFade = CurvedAnimation(parent: _tabController, curve: Curves.easeOut);
    _tabSlide = Tween<Offset>(
      begin: const Offset(0, 0.018),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _tabController, curve: Curves.easeOutCubic));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pill.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final pausedAt = _pausedAt;
      _pausedAt = null;
      if (pausedAt != null &&
          DateTime.now().difference(pausedAt) > const Duration(minutes: 2) &&
          mounted) {
        context.read<AppState>().lockApp();
      }
    }
  }

  void _select(int next) {
    if (next == _index) return;
    Haptics.tap();
    setState(() => _index = next);
    _pill.animateWith(
      SpringSimulation(
        SpringDescription.withDampingRatio(mass: 1, stiffness: 380, ratio: 0.78),
        _pill.value,
        next.toDouble(),
        0,
      ),
    );
    _tabController.forward(from: 0);
  }

  Future<void> _openAdd() async {
    Haptics.medium();
    await Navigator.of(context).push(
      RecedePageRoute<void>(builder: (_) => const TransactionEditorScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = context.select<AppState, int>((s) => s.settings.accent);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final tabs = <Widget>[
      HomeTab(onOpenTab: _select),
      const ActivityTab(),
      const BudgetsTab(),
      const InsightsTab(),
      MoreTab(onOpenTab: _select),
    ];

    return AmbientBackground(
      child: RecedeOnPush(
        child: PopScope(
          canPop: _index == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _index != 0) _select(0);
          },
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: Stack(
              fit: StackFit.expand,
              children: [
                FadeTransition(
                  opacity: _tabFade,
                  child: SlideTransition(
                    position: _tabSlide,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        for (var i = 0; i < tabs.length; i++)
                          Offstage(
                            offstage: i != _index,
                            child: TickerMode(
                              enabled: i == _index,
                              child: tabs[i],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                // Floating add button above the dock.
                Positioned(
                  right: 20,
                  bottom: bottomInset + 98,
                  child: AnimatedScale(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutBack,
                    scale: _index == 4 ? 0.0 : 1.0,
                    child: IgnorePointer(
                      ignoring: _index == 4,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        opacity: _index == 4 ? 0 : 1,
                        child: _AddButton(accent: Color(accent), onTap: _openAdd),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _Dock(
                    index: _index,
                    position: _pill,
                    destinations: _destinations,
                    accent: Color(accent),
                    onTap: _select,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  final Color accent;
  final VoidCallback onTap;
  const _AddButton({required this.accent, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Add transaction',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: MoneeColors.primaryGradient(accent.toARGB32()),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.45),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
            border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 1),
          ),
          child: const Icon(Icons.add_rounded, size: 30, color: Colors.white),
        ),
      ),
    );
  }
}

class _DockDestination {
  final IconData icon;
  final String label;
  const _DockDestination({required this.icon, required this.label});
}

class _Dock extends StatelessWidget {
  final int index;
  final Animation<double> position;
  final List<({IconData icon, String label})> destinations;
  final Color accent;
  final ValueChanged<int> onTap;

  const _Dock({
    required this.index,
    required this.position,
    required this.destinations,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final glassOn = context.select<AppState, bool>((s) => s.settings.glass);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final bar = Container(
      height: 70,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? [const Color(0xE6152036), const Color(0xE60B1322)]
              : [const Color(0xF5FFFFFF), const Color(0xEDF4F7FD)],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: dark ? Colors.white.withValues(alpha: 0.12) : Colors.white,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.45 : 0.14),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth = constraints.maxWidth / destinations.length;
          return Stack(
            children: [
              AnimatedBuilder(
                animation: position,
                builder: (context, _) {
                  final pos = position.value.clamp(0.0, (destinations.length - 1).toDouble());
                  return Positioned(
                    left: pos * tabWidth,
                    top: 0,
                    bottom: 0,
                    width: tabWidth,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            accent.withValues(alpha: dark ? 0.32 : 0.24),
                            accent.withValues(alpha: dark ? 0.15 : 0.12),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: accent.withValues(alpha: 0.50), width: 1.2),
                        boxShadow: [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.24),
                            blurRadius: 16,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              Row(
                children: [
                  for (var i = 0; i < destinations.length; i++)
                    Expanded(
                      child: _DockTab(
                        icon: destinations[i].icon,
                        label: destinations[i].label,
                        selected: i == index,
                        accent: accent,
                        onTap: () => onTap(i),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );

    final wrapped = glassOn
        ? ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: bar,
            ),
          )
        : bar;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 12 + bottomInset),
      child: wrapped,
    );
  }
}

class _DockTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _DockTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final activeColor = dark ? Color.lerp(accent, Colors.white, 0.35)! : Color.lerp(accent, Colors.black, 0.42)!;
    final inactive = context.colors.onSurfaceVariant;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.08 : 1.0,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                child: Icon(icon, size: 22, color: selected ? activeColor : inactive),
              ),
              const SizedBox(height: 4),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 220),
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 10.5,
                  height: 1.1,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? activeColor : inactive,
                ),
                child: Text(label, maxLines: 1, overflow: TextOverflow.clip),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
