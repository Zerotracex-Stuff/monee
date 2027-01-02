import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/message_parser.dart';
import '../data/quick_actions.dart';
import '../data/reminder_service.dart';
import '../screens/activity_tab.dart';
import '../screens/budgets_tab.dart';
import '../screens/home_tab.dart';
import '../screens/insights_tab.dart';
import '../screens/more_tab.dart';
import '../screens/scan_pay_flow.dart';
import '../screens/settings_screen.dart';
import '../screens/transaction_editor.dart';
import '../theme/ambient_background.dart';
import '../theme/app_theme.dart';
import 'recede_route.dart';
import 'ui.dart';
import 'update_sheet.dart';

class MoneeShell extends StatefulWidget {
  /// Tab shown first; defaults to Home. Used by marketing screenshots to
  /// capture each tab without simulating dock taps.
  final int initialIndex;

  /// Whether to quietly check for a newer release after a cold open.
  /// Screenshots and tests turn this off.
  final bool autoCheckUpdates;

  const MoneeShell({super.key, this.initialIndex = 0, this.autoCheckUpdates = true});

  @override
  State<MoneeShell> createState() => _MoneeShellState();
}

class _MoneeShellState extends State<MoneeShell>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late int _index = widget.initialIndex.clamp(0, _destinations.length - 1);
  DateTime? _pausedAt;
  QuickAction? _deferredAction;
  late final Future<void> Function(QuickAction action) _quickHandler = _handleQuickAction;

  late final AppState _app;
  Timer? _autoUpdateTimer;
  bool _autoUpdateArmed = false;
  bool _autoUpdateDone = false;

  /// Unbounded controller eased to the selected tab index for the sliding pill.
  late final AnimationController _pill;
  late final AnimationController _tabController;
  late final Animation<double> _tabFade;
  late final Animation<Offset> _tabSlide;

  /// Tabs are created once so switching tabs never rebuilds the other four.
  late final List<Widget> _tabs;

  static const _destinations = [
    (icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Home'),
    (icon: Icons.receipt_long_outlined, activeIcon: Icons.receipt_long_rounded, label: 'Activity'),
    (icon: Icons.donut_large_outlined, activeIcon: Icons.donut_large_rounded, label: 'Budgets'),
    (icon: Icons.insights_outlined, activeIcon: Icons.insights_rounded, label: 'Insights'),
    (icon: Icons.grid_view_outlined, activeIcon: Icons.grid_view_rounded, label: 'More'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pill = AnimationController.unbounded(vsync: this, value: _index.toDouble());
    _tabController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 1,
    );
    _tabFade = CurvedAnimation(parent: _tabController, curve: Curves.easeOutCubic);
    _tabSlide = Tween<Offset>(
      begin: const Offset(0, 0.012),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _tabController, curve: Curves.easeOutCubic));
    _tabs = <Widget>[
      HomeTab(onOpenTab: _select),
      const ActivityTab(),
      const BudgetsTab(),
      const InsightsTab(),
      MoreTab(onOpenTab: _select),
    ];
    QuickActions.instance.bind(_quickHandler);
    _app = context.read<AppState>();
    _app.addListener(_onAppStateChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAskReminderPermission());
    WidgetsBinding.instance.addPostFrameCallback((_) => _armAutoUpdateCheck());
  }

  void _onAppStateChanged() {
    if (!mounted) return;
    _armAutoUpdateCheck();
  }

  /// Schedules the one-time update check for this app process, once onboarding
  /// is done and the PIN lock (if any) has been unlocked.
  void _armAutoUpdateCheck() {
    if (!widget.autoCheckUpdates || _autoUpdateArmed || _autoUpdateDone) return;
    final s = _app.settings;
    if (!s.onboardingDone || !_app.unlocked) return;
    if (s.demoMode) {
      _autoUpdateDone = true;
      return;
    }
    _autoUpdateArmed = true;
    _autoUpdateTimer?.cancel();
    _autoUpdateTimer = Timer(autoUpdatePromptDelay, _runAutoUpdateCheck);
  }

  Future<void> _runAutoUpdateCheck() async {
    _autoUpdateArmed = false;
    if (!mounted || _autoUpdateDone) return;
    if (!_app.unlocked) return; // Re-armed by the state listener after unlock.
    _autoUpdateDone = true;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    // Never interrupt a screen or sheet the user opened during the delay.
    if (Navigator.of(context).canPop()) return;
    try {
      await maybeAutoPromptForUpdate(context, _app);
    } catch (_) {
      // Automatic checks stay silent on every failure.
    }
  }

  /// Asks for the Android 13+ notification permission once, the first time the
  /// ledger opens with reminders enabled, so bill reminders actually arrive.
  Future<void> _maybeAskReminderPermission() async {
    if (!mounted) return;
    final app = context.read<AppState>();
    final s = app.settings;
    if (!s.onboardingDone || s.remindersPrompted || !s.remindersEnabled) return;
    await app.updateSettings(app.settings.copyWith(remindersPrompted: true));
    final granted = await ReminderService.instance.requestPermission();
    if (!granted && mounted) {
      await app.updateSettings(app.settings.copyWith(remindersEnabled: false));
    }
  }

  Future<void> _handleQuickAction(QuickAction action) async {
    if (!mounted) return;
    final app = context.read<AppState>();
    if (!app.settings.onboardingDone) return;
    if (!app.unlocked) {
      // The lock screen is still covering the app; hold the request until the
      // person unlocks instead of dropping the shared message or tap.
      _deferredAction = action;
      return;
    }
    _deliverQuickAction(action);
  }

  void _deliverQuickAction(QuickAction action) {
    if (!mounted) return;
    final app = context.read<AppState>();
    final navigator = Navigator.of(context);
    final text = (action.text ?? '').trim();
    if (action.type == 'shared' && text.isNotEmpty) {
      final parsed = parseBankMessage(app, text);
      Haptics.tap();
      if (parsed.amount == null) {
        showMoneeSnack(context, 'Couldn’t find an amount in the shared message — add it below', error: true);
      }
      navigator.push(
        RecedePageRoute<void>(
          stack: true,
          builder: (_) => TransactionEditorScreen(
            prefillTitle: parsed.title.trim().isEmpty ? null : parsed.title,
            prefillAmount: parsed.amount,
            prefillIncome: parsed.amount == null ? null : parsed.isIncome,
            prefillCategoryId: parsed.categoryId,
            prefillNote: 'Shared message',
          ),
        ),
      );
    } else if (action.type == 'add') {
      Haptics.medium();
      navigator.push(
        RecedePageRoute<void>(
          stack: true,
          builder: (_) => const TransactionEditorScreen(),
        ),
      );
    } else if (action.type == 'scan_pay') {
      if (!app.settings.scanPayEnabled) {
        Haptics.error();
        showMoneeSnack(context, 'Turn on Scan & pay in Settings to scan a UPI QR', error: true);
        navigator.push(
          RecedePageRoute<void>(
            stack: true,
            builder: (_) => const SettingsScreen(),
          ),
        );
        return;
      }
      Haptics.medium();
      runScanPayFlow(context);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoUpdateTimer?.cancel();
    _app.removeListener(_onAppStateChanged);
    QuickActions.instance.unbind(_quickHandler);
    _pill.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
      final app = context.read<AppState>();
      if (app.secretsRevealed) {
        // Never leave hidden savings visible in the app switcher or after the
        // app is backgrounded: re-mask them and close any open detail routes.
        app.hideHiddenAccounts();
        final navigator = Navigator.of(context);
        if (navigator.canPop()) {
          navigator.popUntil((route) => route.isFirst);
        }
      }
    } else if (state == AppLifecycleState.resumed) {
      final pausedAt = _pausedAt;
      _pausedAt = null;
      if (!mounted) return;
      final app = context.read<AppState>();
      if (pausedAt != null &&
          DateTime.now().difference(pausedAt) > const Duration(minutes: 2)) {
        app.lockApp();
      }
      // Pick up anything shared into Monee while we were in the background.
      QuickActions.instance.consumePending();
      if (app.unlocked) {
        app.autoPostDueRecurring().then((posted) {
          if (posted > 0 && mounted) {
            Haptics.success();
            showMoneeSnack(
              context,
              posted == 1 ? '1 recurring item auto-posted' : '$posted recurring items auto-posted',
            );
          }
        });
      }
    }
  }

  void _select(int next) {
    if (next == _index) return;
    Haptics.tap();
    setState(() => _index = next);
    _pill.animateTo(
      next.toDouble(),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
    _tabController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final showAdd = _index != 4;
    final demoMode = context.select<AppState, bool>((s) => s.settings.demoMode);
    final quickReady = context.select<AppState, bool>(
      (s) => s.settings.onboardingDone && s.unlocked,
    );
    if (quickReady && _deferredAction != null) {
      final queued = _deferredAction!;
      _deferredAction = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _deliverQuickAction(queued);
      });
    }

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
                        for (var i = 0; i < _tabs.length; i++)
                          Offstage(
                            offstage: i != _index,
                            child: TickerMode(
                              enabled: i == _index,
                              child: _tabs[i],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                // Way out of the sample data, floating opposite the add button.
                if (demoMode)
                  Positioned(
                    left: 20,
                    bottom: bottomInset + 105,
                    child: const _ExitDemoButton(),
                  ),
                // Add button above the dock.
                Positioned(
                  right: 20,
                  bottom: bottomInset + 96,
                  child: IgnorePointer(
                    ignoring: !showAdd,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                      opacity: showAdd ? 1 : 0,
                      child: const _AddButton(),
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

class _ExitDemoButton extends StatelessWidget {
  const _ExitDemoButton();

  Future<void> _confirmExit(BuildContext context) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Exit demo mode?',
      message: 'This removes the sample accounts, transactions, budgets, goals and receipts, then takes you back to onboarding.',
      confirmLabel: 'Exit demo',
      danger: true,
    );
    if (!ok || !context.mounted) return;
    Haptics.medium();
    await context.read<AppState>().exitDemoMode();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final glassOn = context.select<AppState, bool>((s) => s.settings.glass);
    final dark = context.isDark;
    final radius = BorderRadius.circular(Radii.pill);
    final fill = glassOn
        ? (dark ? const Color(0xF21E2226) : const Color(0xF7FFFFFF))
        : context.softSurface;
    return Semantics(
      button: true,
      label: 'Exit demo mode',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.28 : 0.08),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: fill,
          shape: StadiumBorder(side: BorderSide(color: colors.primary.withValues(alpha: 0.35))),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => _confirmExit(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.logout_rounded, size: 16, color: colors.primary),
                  const SizedBox(width: 6),
                  Text(
                    'Exit demo',
                    style: context.texts.labelMedium?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      label: 'Add transaction',
      child: Material(
        color: colors.primary,
        shape: const CircleBorder(),
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            Haptics.medium();
            Navigator.of(context).push(
              RecedePageRoute<void>(
                stack: true,
                builder: (_) => const TransactionEditorScreen(),
              ),
            );
          },
          child: SizedBox(
            width: 56,
            height: 56,
            child: Icon(Icons.add_rounded, size: 28, color: colors.onPrimary),
          ),
        ),
      ),
    );
  }
}

class _Dock extends StatelessWidget {
  final int index;
  final Animation<double> position;
  final List<({IconData icon, IconData activeIcon, String label})> destinations;
  final ValueChanged<int> onTap;

  const _Dock({
    required this.index,
    required this.position,
    required this.destinations,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final tint = context.colors.primary;
    final dark = context.isDark;
    final glassOn = context.select<AppState, bool>((s) => s.settings.glass);
    final radius = BorderRadius.circular(Radii.lg);

    final surface = DecoratedBox(
      decoration: BoxDecoration(
        color: glassOn ? null : context.softSurface,
        gradient: glassOn
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: dark
                    ? const [Color(0xD91E2226), Color(0xC2171A1D)]
                    : const [Color(0xD9FFFFFF), Color(0xC2F7F6F2)],
              )
            : null,
        borderRadius: radius,
        border: Border.all(color: context.hairline),
      ),
      child: SizedBox(
        height: 64,
        child: Padding(
          padding: const EdgeInsets.all(6),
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
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: tint.withValues(alpha: dark ? 0.16 : 0.10),
                            borderRadius: BorderRadius.circular(Radii.md),
                            border: Border.all(color: tint.withValues(alpha: 0.28)),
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
                            activeIcon: destinations[i].activeIcon,
                            label: destinations[i].label,
                            selected: i == index,
                            onTap: () => onTap(i),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 12 + bottomInset),
      // Neutral shadow lives outside the clip; the dock is the one chrome
      // surface that gets a real backdrop blur when glass is on (one layer,
      // fixed at the bottom of the screen).
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.30 : 0.07),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: glassOn
              ? BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: surface,
                )
              : surface,
        ),
      ),
    );
  }
}

class _DockTab extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DockTab({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = selected ? colors.onSurface : colors.onSurfaceVariant;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.md),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? activeIcon : icon, size: 22, color: fg),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 11,
                height: 1.1,
                letterSpacing: 0,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
