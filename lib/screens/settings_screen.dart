import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_version.dart';
import '../data/app_share.dart';
import '../data/app_state.dart';
import '../data/currency.dart';
import '../data/models.dart';
import '../data/reminder_service.dart';
import '../data/security_service.dart';
import '../data/upi_launcher.dart';
import '../theme/ambient_background.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';
import '../widgets/update_sheet.dart';
import 'home_customize_screen.dart';

Future<String?> _askPin(
  BuildContext context, {
  required String title,
  required String subtitle,
  String confirmLabel = 'Continue',
}) {
  final controller = TextEditingController();
  return showGlassSheet<String>(context, (sheetContext) {
    return StatefulBuilder(
      builder: (context, setSheetState) {
        void submit() {
          final pin = controller.text.trim();
          if (pin.length != 4) {
            Haptics.error();
            showMoneeSnack(sheetContext, 'Enter exactly 4 digits', error: true);
            return;
          }
          Navigator.pop(sheetContext, pin);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(title: title, subtitle: subtitle),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textAlign: TextAlign.center,
              onChanged: (_) => setSheetState(() {}),
              style: sheetContext.texts.headlineMedium?.copyWith(letterSpacing: 14, fontFamily: 'Sora'),
              decoration: const InputDecoration(
                counterText: '',
                hintText: '••••',
              ),
            ),
            const SizedBox(height: 18),
            GradientButton(
              label: confirmLabel,
              icon: Icons.lock_rounded,
              onPressed: controller.text.trim().length == 4 ? submit : null,
            ),
            const SizedBox(height: 8),
            SoftButton(label: 'Cancel', onPressed: () => Navigator.pop(sheetContext)),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }).whenComplete(controller.dispose);
}

Future<bool> _verifyHiddenAccess(BuildContext context) async {
  final state = context.read<AppState>();
  if (!state.settings.pinEnabled) return true;
  final pin = await _askPin(
    context,
    title: 'Enter your PIN',
    subtitle: 'Hidden savings are protected by your app lock.',
    confirmLabel: 'Unlock',
  );
  if (pin == null || !context.mounted) return false;
  if (!state.checkPin(pin)) {
    Haptics.error();
    showMoneeSnack(context, 'That PIN is incorrect', error: true);
    return false;
  }
  return true;
}

Future<void> manageHiddenSavings(BuildContext context) async {
  final state = context.read<AppState>();
  if (state.hiddenAccountCount > 0 && !state.secretsRevealed) {
    final ok = await _verifyHiddenAccess(context);
    if (!ok || !context.mounted) return;
  }
  await showGlassSheet<void>(context, (sheetContext) {
    return Consumer<AppState>(
      builder: (context, state, _) {
        final hidden = state.settings.hiddenAccountIds.toSet();
        final accounts = state.allAccounts;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHeader(
              title: 'Hidden savings',
              subtitle: 'Hidden accounts vanish from your balance, activity, insights, budgets and pickers until you reveal them.',
            ),
            if (accounts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text('Add an account first, then come back to hide it here.', style: context.texts.bodySmall),
              )
            else
              for (final account in accounts) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: Color(account.color).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(iconFor(account.icon), color: Color(account.color), size: 21),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(account.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.texts.titleSmall),
                            const SizedBox(height: 2),
                            Text(
                              state.money(state.accountBalance(account.id), currency: account.currency),
                              style: context.texts.bodySmall?.copyWith(fontFamily: 'Sora', fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: hidden.contains(account.id),
                        onChanged: (value) {
                          Haptics.tap();
                          state.setAccountHidden(account.id, value);
                        },
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: context.colors.outline.withValues(alpha: 0.16)),
              ],
            const SizedBox(height: 12),
            Text(
              state.settings.pinEnabled
                  ? 'Tip: with PIN lock on, revealing or managing hidden savings asks for your PIN first. They hide again when the app locks or goes to the background.'
                  : 'Tip: turn on PIN lock in Security to protect hidden savings with a PIN. They hide again when you reveal them and lock or leave the app.',
              style: context.texts.bodySmall?.copyWith(fontSize: 11.5, height: 1.45),
            ),
            const SizedBox(height: 14),
            if (state.hiddenAccountCount > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  state.secretsRevealed
                      ? 'Hidden savings are currently visible across the app.'
                      : 'Hidden savings are currently masked across the app.',
                  textAlign: TextAlign.center,
                  style: context.texts.labelSmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
              ),
            SoftButton(label: 'Done', onPressed: () => Navigator.pop(sheetContext)),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  });
}

Future<void> _toggleBiometric(BuildContext context, bool enable) async {
  final state = context.read<AppState>();
  if (!enable) {
    await state.updateSettings(state.settings.copyWith(biometricEnabled: false));
    return;
  }
  final available = await SecurityService.instance.canAuthenticate();
  if (!context.mounted) return;
  if (!available) {
    Haptics.error();
    showMoneeSnack(context, 'Set up fingerprint or face unlock in system settings first', error: true);
    return;
  }
  final ok = await SecurityService.instance.authenticate(
    title: 'Enable biometric unlock',
    subtitle: 'Confirm it’s you to turn this on',
  );
  if (!context.mounted) return;
  if (!ok) return;
  await state.updateSettings(state.settings.copyWith(biometricEnabled: true));
  if (!context.mounted) return;
  Haptics.success();
  showMoneeSnack(context, 'Biometric unlock is on');
}

Future<void> _toggleReminders(BuildContext context, bool enable) async {
  final state = context.read<AppState>();
  if (enable) {
    final granted = await ReminderService.instance.requestPermission();
    if (!context.mounted) return;
    if (!granted) {
      Haptics.error();
      showMoneeSnack(context, 'Allow notifications for Monee in system settings to get reminders', error: true);
      return;
    }
  }
  await state.updateSettings(state.settings.copyWith(remindersEnabled: enable, remindersPrompted: true));
  if (!context.mounted) return;
  Haptics.tap();
  if (enable) showMoneeSnack(context, 'Bill reminders are on');
}

Future<void> toggleHiddenReveal(BuildContext context, bool reveal) async {
  final state = context.read<AppState>();
  if (!reveal) {
    state.hideHiddenAccounts();
    return;
  }
  final ok = await _verifyHiddenAccess(context);
  if (!ok || !context.mounted) return;
  await state.revealHiddenAccounts();
  if (!context.mounted) return;
  Haptics.success();
  showMoneeSnack(context, 'Hidden savings are visible for this session');
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _editName(BuildContext context) async {
    final state = context.read<AppState>();
    final controller = TextEditingController(text: state.settings.name);
    await showGlassSheet<void>(context, (sheetContext) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHeader(title: 'Your name', subtitle: 'Used for the greeting on your dashboard.'),
          MoneeTextField(controller: controller, label: 'Name', hint: 'e.g. Alex', icon: Icons.person_rounded, autofocus: true),
          const SizedBox(height: 16),
          GradientButton(
            label: 'Save name',
            icon: Icons.check_rounded,
            onPressed: () async {
              await state.updateSettings(state.settings.copyWith(name: controller.text.trim()));
              if (sheetContext.mounted) Navigator.pop(sheetContext);
            },
          ),
          const SizedBox(height: 8),
        ],
      );
    });
    controller.dispose();
  }

  Future<void> _enablePin(BuildContext context) async {
    final state = context.read<AppState>();
    final pin = await _askPin(context, title: 'Choose a PIN', subtitle: 'Pick a 4-digit PIN to lock Monee when it is in the background.', confirmLabel: 'Next');
    if (pin == null || !context.mounted) return;
    final confirm = await _askPin(context, title: 'Confirm your PIN', subtitle: 'Enter the same 4 digits once more.', confirmLabel: 'Enable lock');
    if (confirm == null || !context.mounted) return;
    if (pin != confirm) {
      Haptics.error();
      showMoneeSnack(context, 'Those PINs did not match', error: true);
      return;
    }
    await state.setPin(pin);
    if (!context.mounted) return;
    Haptics.success();
    showMoneeSnack(context, 'PIN lock enabled');
  }

  Future<void> _changePin(BuildContext context) async {
    final state = context.read<AppState>();
    final current = await _askPin(context, title: 'Current PIN', subtitle: 'Verify it is really you before changing the PIN.', confirmLabel: 'Verify');
    if (current == null || !context.mounted) return;
    if (!await state.verifyPin(current)) {
      if (context.mounted) {
        Haptics.error();
        showMoneeSnack(context, 'That PIN is incorrect', error: true);
      }
      return;
    }
    if (!context.mounted) return;
    final pin = await _askPin(context, title: 'New PIN', subtitle: 'Choose your new 4-digit PIN.', confirmLabel: 'Next');
    if (pin == null || !context.mounted) return;
    final confirm = await _askPin(context, title: 'Confirm new PIN', subtitle: 'Enter the new PIN again.', confirmLabel: 'Save PIN');
    if (confirm == null || !context.mounted) return;
    if (pin != confirm) {
      Haptics.error();
      showMoneeSnack(context, 'Those PINs did not match', error: true);
      return;
    }
    await state.setPin(pin);
    if (!context.mounted) return;
    Haptics.success();
    showMoneeSnack(context, 'PIN updated');
  }

  Future<void> _disablePin(BuildContext context) async {
    final state = context.read<AppState>();
    final current = await _askPin(context, title: 'Enter your PIN', subtitle: 'Confirm your PIN to turn off the app lock.', confirmLabel: 'Turn off lock');
    if (current == null || !context.mounted) return;
    final ok = await state.disablePin(current);
    if (!context.mounted) return;
    if (ok) {
      Haptics.success();
      showMoneeSnack(context, 'PIN lock turned off');
    } else {
      Haptics.error();
      showMoneeSnack(context, 'That PIN is incorrect', error: true);
    }
  }

  Future<void> _loadDemo(BuildContext context) async {
    final state = context.read<AppState>();
    final ok = await showConfirmDialog(
      context,
      title: 'Load demo data?',
      message: 'This replaces everything currently in the app with a rich three-month sample: three accounts, dozens of transactions, budgets, goals, templates and receipts.',
      confirmLabel: 'Load demo data',
      danger: true,
    );
    if (!ok || !context.mounted) return;
    await state.loadDemoData();
    if (!context.mounted) return;
    Haptics.success();
    showMoneeSnack(context, 'Demo data loaded');
  }

  Future<void> _reset(BuildContext context) async {
    final state = context.read<AppState>();
    final ok = await showConfirmDialog(
      context,
      title: 'Reset all data?',
      message: 'Every account, transaction, budget, goal and template will be deleted from this device. Your preferences are kept.',
      confirmLabel: 'Delete everything',
      danger: true,
    );
    if (!ok || !context.mounted) return;
    await state.resetAll();
    if (!context.mounted) return;
    Haptics.medium();
    showMoneeSnack(context, 'All data cleared');
  }

  Future<void> _refreshRates(BuildContext context) async {
    final state = context.read<AppState>();
    final ok = await state.refreshRates();
    if (!context.mounted) return;
    Haptics.tap();
    showMoneeSnack(context, ok ? 'Exchange rates updated' : 'Could not fetch rates — keeping saved values', error: !ok);
  }

  Future<void> _pickScanPayAccount(BuildContext context) async {
    final state = context.read<AppState>();
    final current = state.settings;
    final accounts = state.scanPayAccounts;
    final result = await showGlassSheet<String>(context, (sheetContext) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHeader(
            title: 'Default account',
            subtitle: 'Which account new UPI payments are recorded against.',
          ),
          _ModeOption(
            icon: Icons.history_rounded,
            title: 'Last used',
            subtitle: 'Remember the account from your previous UPI payment',
            selected: current.scanPayAccountMode == kScanPayModeLast,
            onTap: () => Navigator.of(sheetContext).pop(kScanPayModeLast),
          ),
          const SizedBox(height: 8),
          _ModeOption(
            icon: Icons.touch_app_rounded,
            title: 'Ask every time',
            subtitle: 'Choose an account on each payment',
            selected: current.scanPayAccountMode == kScanPayModeAsk,
            onTap: () => Navigator.of(sheetContext).pop(kScanPayModeAsk),
          ),
          const SizedBox(height: 16),
          Text('Always use', style: sheetContext.texts.labelSmall),
          const SizedBox(height: 8),
          if (accounts.isEmpty)
            Text('Add an account first to pick one here.', style: sheetContext.texts.bodySmall)
          else
            for (final account in accounts)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _ModeOption(
                  icon: iconFor(account.icon),
                  iconColor: Color(account.color),
                  title: account.name,
                  subtitle: '${account.currency} · always use this account',
                  selected: current.scanPayAccountMode == kScanPayModeFixed && current.scanPayAccountId == account.id,
                  onTap: () => Navigator.of(sheetContext).pop('fixed:${account.id}'),
                ),
              ),
          const SizedBox(height: 8),
          SoftButton(label: 'Cancel', onPressed: () => Navigator.of(sheetContext).pop()),
          const SizedBox(height: 4),
        ],
      );
    });
    if (result == null || !context.mounted) return;
    final latest = state.settings;
    if (result == kScanPayModeLast) {
      await state.updateSettings(latest.copyWith(scanPayAccountMode: kScanPayModeLast, scanPayAccountId: null));
    } else if (result == kScanPayModeAsk) {
      await state.updateSettings(latest.copyWith(scanPayAccountMode: kScanPayModeAsk, scanPayAccountId: null));
    } else if (result.startsWith('fixed:')) {
      await state.updateSettings(latest.copyWith(
        scanPayAccountMode: kScanPayModeFixed,
        scanPayAccountId: result.substring('fixed:'.length),
      ));
    }
  }

  Future<void> _pickScanPayCategory(BuildContext context) async {
    final state = context.read<AppState>();
    final current = state.settings;
    final categories = state.scanPayCategories;
    final result = await showGlassSheet<String>(context, (sheetContext) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHeader(
            title: 'Default category',
            subtitle: 'How new UPI payments are filed in budgets and insights.',
          ),
          _ModeOption(
            icon: Icons.history_rounded,
            title: 'Last used',
            subtitle: 'Remember the category from your previous UPI payment',
            selected: current.scanPayCategoryMode == kScanPayModeLast,
            onTap: () => Navigator.of(sheetContext).pop(kScanPayModeLast),
          ),
          const SizedBox(height: 8),
          _ModeOption(
            icon: Icons.touch_app_rounded,
            title: 'Ask every time',
            subtitle: 'Choose a category on each payment',
            selected: current.scanPayCategoryMode == kScanPayModeAsk,
            onTap: () => Navigator.of(sheetContext).pop(kScanPayModeAsk),
          ),
          const SizedBox(height: 16),
          Text('Always use', style: sheetContext.texts.labelSmall),
          const SizedBox(height: 8),
          if (categories.isEmpty)
            Text('Add an expense category first to pick one here.', style: sheetContext.texts.bodySmall)
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final category in categories)
                  ChoicePill(
                    label: category.name,
                    icon: iconFor(category.icon),
                    selected: current.scanPayCategoryMode == kScanPayModeFixed && current.scanPayCategoryId == category.id,
                    onTap: () => Navigator.of(sheetContext).pop('fixed:${category.id}'),
                  ),
              ],
            ),
          const SizedBox(height: 16),
          SoftButton(label: 'Cancel', onPressed: () => Navigator.of(sheetContext).pop()),
          const SizedBox(height: 4),
        ],
      );
    });
    if (result == null || !context.mounted) return;
    final latest = state.settings;
    if (result == kScanPayModeLast) {
      await state.updateSettings(latest.copyWith(scanPayCategoryMode: kScanPayModeLast, scanPayCategoryId: null));
    } else if (result == kScanPayModeAsk) {
      await state.updateSettings(latest.copyWith(scanPayCategoryMode: kScanPayModeAsk, scanPayCategoryId: null));
    } else if (result.startsWith('fixed:')) {
      await state.updateSettings(latest.copyWith(
        scanPayCategoryMode: kScanPayModeFixed,
        scanPayCategoryId: result.substring('fixed:'.length),
      ));
    }
  }

  Future<void> _pickScanPayUpiApp(BuildContext context) async {
    final state = context.read<AppState>();
    final apps = await UpiLauncher.listUpiApps();
    if (!context.mounted) return;
    final current = state.settings.defaultUpiAppPackage?.trim() ?? '';
    const askChoice = '__ask__';
    final result = await showGlassSheet<String>(context, (sheetContext) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHeader(
            title: 'Default UPI app',
            subtitle: 'Open a specific UPI app directly, or let Android show the chooser each payment.',
          ),
          _ModeOption(
            icon: Icons.apps_rounded,
            title: 'Ask every time',
            subtitle: 'Show Android’s UPI app chooser each time',
            selected: current.isEmpty,
            onTap: () => Navigator.of(sheetContext).pop(askChoice),
          ),
          const SizedBox(height: 8),
          if (apps.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No UPI apps found on this phone yet. Choose Ask every time to use Android’s app chooser.',
                style: sheetContext.texts.bodySmall,
              ),
            )
          else
            for (final app in apps)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _ModeOption(
                  icon: Icons.account_balance_wallet_rounded,
                  iconColor: MoneeColors.indigo,
                  title: app.label,
                  subtitle: 'Always use ${app.label}',
                  selected: current == app.packageName,
                  onTap: () => Navigator.of(sheetContext).pop(app.packageName),
                ),
              ),
          const SizedBox(height: 8),
          SoftButton(label: 'Cancel', onPressed: () => Navigator.of(sheetContext).pop()),
          const SizedBox(height: 4),
        ],
      );
    });
    if (result == null || !context.mounted) return;
    final latest = state.settings;
    if (result == askChoice) {
      await state.updateSettings(latest.copyWith(
        defaultUpiAppPackage: null,
        defaultUpiAppLabel: null,
      ));
      return;
    }
    UpiAppInfo? chosen;
    for (final app in apps) {
      if (app.packageName == result) {
        chosen = app;
        break;
      }
    }
    if (chosen == null) return;
    await state.updateSettings(latest.copyWith(
      defaultUpiAppPackage: chosen.packageName,
      defaultUpiAppLabel: chosen.label,
    ));
  }

  Future<void> _pickScanPayRetryWindow(BuildContext context) async {
    final state = context.read<AppState>();
    var seconds = state.settings.scanPayRetrySeconds;
    await showGlassSheet<void>(context, (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetHeader(
                title: 'Retry & cancel window',
                subtitle: 'Show inline Retry and Cancel on Activity for this long after Scan & Pay records a payment.',
              ),
              const SizedBox(height: 10),
              Center(
                child: Text(
                  retryWindowLabel(seconds),
                  key: const Key('scan-pay-retry-value'),
                  style: context.texts.headlineSmall?.copyWith(
                    fontFamily: 'Sora',
                    color: context.colors.primary,
                  ),
                ),
              ),
              Slider(
                key: const Key('scan-pay-retry-slider'),
                value: seconds.toDouble().clamp(
                  kScanPayRetryMinSeconds.toDouble(),
                  kScanPayRetryMaxSeconds.toDouble(),
                ).toDouble(),
                min: kScanPayRetryMinSeconds.toDouble(),
                max: kScanPayRetryMaxSeconds.toDouble(),
                divisions: (kScanPayRetryMaxSeconds - kScanPayRetryMinSeconds) ~/ kScanPayRetryStepSeconds,
                label: retryWindowLabel(seconds),
                onChanged: (value) {
                  final next = ((value / kScanPayRetryStepSeconds).round() * kScanPayRetryStepSeconds)
                      .clamp(kScanPayRetryMinSeconds, kScanPayRetryMaxSeconds);
                  setSheetState(() => seconds = next);
                },
                onChangeEnd: (value) {
                  final next = ((value / kScanPayRetryStepSeconds).round() * kScanPayRetryStepSeconds)
                      .clamp(kScanPayRetryMinSeconds, kScanPayRetryMaxSeconds);
                  Haptics.tap();
                  state.updateSettings(state.settings.copyWith(scanPayRetrySeconds: next));
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Applies to payments already showing Retry and Cancel too. Default is 1 minute.',
                  style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                ),
              ),
              const SizedBox(height: 18),
              GradientButton(
                label: 'Done',
                icon: Icons.check_rounded,
                onPressed: () => Navigator.pop(sheetContext),
              ),
              const SizedBox(height: 4),
            ],
          );
        },
      );
    });
  }

  Future<void> _resetScanPayRemembered(BuildContext context) async {
    final state = context.read<AppState>();
    await state.resetScanPayRemembered();
    if (!context.mounted) return;
    Haptics.success();
    showMoneeSnack(context, 'Remembered scan & pay choices cleared');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.settings;
    return AmbientScaffold(
      appBar: AppBar(
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(child: GlassIconButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop())),
        ),
        title: Text('Settings', style: context.texts.titleLarge),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 40 + context.bottomInset),
        children: [
          // Profile
          GlassCard(
            radius: 24,
            padding: const EdgeInsets.all(16),
            onTap: () => _editName(context),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: MoneeColors.primaryGradient(s.accent),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.person_rounded, color: Colors.white, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.name.trim().isEmpty ? 'Add your name' : s.name.trim(), style: context.texts.titleMedium),
                      const SizedBox(height: 3),
                      Text('Personalise your dashboard greeting', style: context.texts.bodySmall?.copyWith(fontSize: 11.5)),
                    ],
                  ),
                ),
                Icon(Icons.edit_rounded, size: 18, color: context.colors.onSurfaceVariant),
              ],
            ),
          ),

          _Label('Appearance'),
          GlassCard(
            radius: 24,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Theme', style: context.texts.titleSmall),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (final entry in const {'system': 'System', 'light': 'Light', 'dark': 'Dark'}.entries) ...[
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: entry.key == 'dark' ? 0 : 8),
                          child: ChoicePill(
                            label: entry.value,
                            icon: entry.key == 'system'
                                ? Icons.brightness_auto_rounded
                                : (entry.key == 'light' ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
                            selected: s.themeMode == entry.key,
                            onTap: () {
                                Haptics.tap();
                                state.updateSettings(s.copyWith(themeMode: entry.key));
                              },
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 18),
                Text('Accent colour', style: context.texts.titleSmall),
                const SizedBox(height: 4),
                Text('Tints buttons, highlights and the floating add button.', style: context.texts.bodySmall?.copyWith(fontSize: 11.5)),
                const SizedBox(height: 12),
                ColorPickerRow(
                  selectedValue: s.accent,
                  onSelected: (value) {
                    Haptics.tap();
                    state.updateSettings(s.copyWith(accent: value));
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            radius: 24,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _SwitchTile(
                  icon: Icons.blur_on_rounded,
                  title: 'Layered glass',
                  subtitle: 'Frosted surfaces with backdrop blur',
                  value: s.glass,
                  onChanged: (v) => state.updateSettings(s.copyWith(glass: v)),
                ),
                _SwitchTile(
                  icon: Icons.wb_twilight_rounded,
                  title: 'Ambient light',
                  subtitle: 'Slow drifting colour blobs behind content',
                  value: s.ambient,
                  onChanged: (v) => state.updateSettings(s.copyWith(ambient: v)),
                ),
                _SwitchTile(
                  icon: Icons.animation_rounded,
                  title: 'Animations',
                  subtitle: 'Rolling numbers and motion effects',
                  value: s.animations,
                  onChanged: (v) => state.updateSettings(s.copyWith(animations: v)),
                ),
                _SwitchTile(
                  icon: Icons.vibration_rounded,
                  title: 'Haptic feedback',
                  subtitle: 'Subtle vibrations on taps and saves',
                  value: s.haptics,
                  onChanged: (v) => state.updateSettings(s.copyWith(haptics: v)),
                  last: true,
                ),
              ],
            ),
          ),

          _Label('Money & formats'),
          GlassCard(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Base currency', style: context.texts.titleSmall),
                const SizedBox(height: 4),
                Text('Balances, budgets and insights are converted to this currency.', style: context.texts.bodySmall?.copyWith(fontSize: 11.5)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: context.softSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.colors.outline.withValues(alpha: 0.4)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: kCurrencies.any((c) => c.code == s.baseCurrency) ? s.baseCurrency : 'USD',
                      isExpanded: true,
                      borderRadius: BorderRadius.circular(18),
                      dropdownColor: context.isDark ? const Color(0xFF121A2C) : Colors.white,
                      items: [
                        for (final c in kCurrencies)
                          DropdownMenuItem(
                            value: c.code,
                            child: Text('${c.code} · ${c.symbol} ${c.name}', overflow: TextOverflow.ellipsis, style: context.texts.bodyMedium),
                          ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        Haptics.tap();
                        state.updateSettings(s.copyWith(baseCurrency: value));
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.ratesUpdated == null ? 'Using built-in fallback exchange rates.' : 'Rates last updated ${s.ratesUpdated!.replaceFirst('T', ' ').substring(0, 16)}.',
                        style: context.texts.bodySmall?.copyWith(fontSize: 11),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _refreshRates(context),
                      child: const Text('Refresh rates'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Date format', style: context.texts.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final f in const ['MMM d, yyyy', 'dd/MM/yyyy', 'MM/dd/yyyy', 'yyyy-MM-dd', 'd MMM yyyy'])
                      ChoicePill(
                        label: state.formatDateSample(f),
                        selected: s.dateFormat == f,
                        onTap: () {
                          Haptics.tap();
                          state.updateSettings(s.copyWith(dateFormat: f));
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('First day of week', style: context.texts.titleSmall),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ChoicePill(
                        label: 'Monday',
                        selected: s.firstDayOfWeek == 1,
                        onTap: () {
                          Haptics.tap();
                          state.updateSettings(s.copyWith(firstDayOfWeek: 1));
                        },
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoicePill(
                        label: 'Sunday',
                        selected: s.firstDayOfWeek == 7,
                        onTap: () {
                          Haptics.tap();
                          state.updateSettings(s.copyWith(firstDayOfWeek: 7));
                        },
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            radius: 24,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Budget alert threshold', style: context.texts.titleSmall),
                          const SizedBox(height: 2),
                          Text('Warn me when spending reaches ${(s.budgetAlertThreshold * 100).round()}% of a budget', style: context.texts.bodySmall?.copyWith(fontSize: 11.5)),
                        ],
                      ),
                    ),
                    Text('${(s.budgetAlertThreshold * 100).round()}%', style: context.texts.titleMedium?.copyWith(fontFamily: 'Sora', color: context.colors.primary)),
                  ],
                ),
                Slider(
                  value: s.budgetAlertThreshold.clamp(0.5, 1.0),
                  min: 0.5,
                  max: 1.0,
                  divisions: 10,
                  label: '${(s.budgetAlertThreshold * 100).round()}%',
                  onChanged: (value) {
                    state.updateSettings(s.copyWith(budgetAlertThreshold: (value * 20).round() / 20));
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            radius: 24,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _SwitchTile(
                  icon: Icons.visibility_off_rounded,
                  title: 'Hide amounts by default',
                  subtitle: 'Masks balances until you reveal them',
                  value: s.hideAmounts,
                  onChanged: (v) => state.updateSettings(s.copyWith(hideAmounts: v)),
                  last: true,
                ),
                SettingTile(
                  icon: Icons.tune_rounded,
                  iconColor: context.colors.primary,
                  title: 'Customize Home',
                  subtitle: 'Show or hide sections, drag to rearrange them, and pick which accounts count in Total balance and the account strip',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => openHomeCustomization(context),
                ),
              ],
            ),
          ),

          _Label('Scan & pay'),
          GlassCard(
            radius: 24,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _SwitchTile(
                  icon: Icons.qr_code_scanner_rounded,
                  title: 'Scan & pay',
                  subtitle: 'Scan UPI QR codes and pay in any installed UPI app',
                  value: s.scanPayEnabled,
                  onChanged: (v) {
                    Haptics.tap();
                    state.updateSettings(state.settings.copyWith(scanPayEnabled: v));
                  },
                ),
                SettingTile(
                  icon: Icons.account_balance_wallet_rounded,
                  iconColor: MoneeColors.mintDeep,
                  title: 'Default account',
                  subtitle: _scanPayAccountSummary(state),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => _pickScanPayAccount(context),
                ),
                Divider(height: 1, indent: 60, color: context.colors.outline.withValues(alpha: 0.18)),
                SettingTile(
                  icon: Icons.category_rounded,
                  iconColor: MoneeColors.indigo,
                  title: 'Default category',
                  subtitle: _scanPayCategorySummary(state),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => _pickScanPayCategory(context),
                ),
                Divider(height: 1, indent: 60, color: context.colors.outline.withValues(alpha: 0.18)),
                SettingTile(
                  icon: Icons.open_in_new_rounded,
                  iconColor: MoneeColors.indigo,
                  title: 'UPI app',
                  subtitle: _scanPayUpiAppSummary(state),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => _pickScanPayUpiApp(context),
                ),
                Divider(height: 1, indent: 60, color: context.colors.outline.withValues(alpha: 0.18)),
                SettingTile(
                  key: const Key('setting-scan-pay-retry-window'),
                  icon: Icons.timer_outlined,
                  iconColor: MoneeColors.mintDeep,
                  title: 'Retry & cancel window',
                  subtitle: 'Inline Retry and Cancel on Activity · ${retryWindowLabel(s.scanPayRetrySeconds)}',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => _pickScanPayRetryWindow(context),
                ),
                Divider(height: 1, indent: 60, color: context.colors.outline.withValues(alpha: 0.18)),
                SettingTile(
                  icon: Icons.restart_alt_rounded,
                  iconColor: MoneeColors.amber,
                  title: 'Reset remembered choices',
                  subtitle: (s.scanPayLastAccountId == null &&
                          s.scanPayLastCategoryId == null &&
                          s.scanPayUpiCategories.isEmpty &&
                          s.scanPayUpiTitles.isEmpty)
                      ? 'Nothing remembered yet'
                      : 'Forget last used account, category and per-payee memory',
                  trailing: (s.scanPayLastAccountId == null &&
                          s.scanPayLastCategoryId == null &&
                          s.scanPayUpiCategories.isEmpty &&
                          s.scanPayUpiTitles.isEmpty)
                      ? null
                      : const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: (s.scanPayLastAccountId == null &&
                          s.scanPayLastCategoryId == null &&
                          s.scanPayUpiCategories.isEmpty &&
                          s.scanPayUpiTitles.isEmpty)
                      ? null
                      : () => _resetScanPayRemembered(context),
                ),
              ],
            ),
          ),

          _Label('Hidden savings'),
          GlassCard(
            radius: 24,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                SettingTile(
                  icon: state.hiddenAccountCount > 0 ? Icons.shield_rounded : Icons.visibility_off_rounded,
                  iconColor: MoneeColors.indigo,
                  title: 'Secret savings',
                  subtitle: state.hiddenAccountCount == 0
                      ? 'Hide accounts like secret money from balances and lists'
                      : '${state.hiddenAccountCount} hidden account${state.hiddenAccountCount == 1 ? '' : 's'} · ${state.secretsRevealed ? 'visible this session' : 'masked across the app'}',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => manageHiddenSavings(context),
                ),
                if (state.hiddenAccountCount > 0) ...[
                  Divider(height: 1, indent: 60, color: context.colors.outline.withValues(alpha: 0.18)),
                  _SwitchTile(
                    icon: state.secretsRevealed ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                    title: 'Reveal hidden savings',
                    subtitle: 'Show them across the app until you hide, lock or leave',
                    value: state.secretsRevealed,
                    onChanged: (v) => toggleHiddenReveal(context, v),
                    last: true,
                  ),
                ],
              ],
            ),
          ),

          _Label('Security'),
          GlassCard(
            radius: 24,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                SettingTile(
                  icon: s.pinEnabled ? Icons.lock_rounded : Icons.lock_open_rounded,
                  title: s.pinEnabled ? 'PIN lock is on' : 'Turn on PIN lock',
                  subtitle: s.pinEnabled ? 'Ask for a 4-digit PIN when Monee opens' : 'Protect your finances with a 4-digit PIN',
                  trailing: Switch(
                    value: s.pinEnabled,
                    onChanged: (value) {
                      if (value) {
                        _enablePin(context);
                      } else {
                        _disablePin(context);
                      }
                    },
                  ),
                ),
                if (s.pinEnabled) ...[
                  Divider(height: 1, color: context.colors.outline.withValues(alpha: 0.2)),
                  SettingTile(
                    icon: Icons.password_rounded,
                    title: 'Change PIN',
                    subtitle: 'Verify your current PIN, then choose a new one',
                    onTap: () => _changePin(context),
                  ),
                  Divider(height: 1, indent: 64, color: context.colors.outline.withValues(alpha: 0.18)),
                  _SwitchTile(
                    icon: Icons.fingerprint_rounded,
                    title: 'Biometric unlock',
                    subtitle: 'Use fingerprint or face instead of typing your PIN',
                    value: s.biometricEnabled,
                    onChanged: (v) => _toggleBiometric(context, v),
                    last: true,
                  ),
                ],
                Divider(height: 1, color: context.colors.outline.withValues(alpha: 0.2)),
                _SwitchTile(
                  icon: Icons.security_rounded,
                  title: 'Hide in app switcher',
                  subtitle: 'Blur recent-apps previews and block screenshots',
                  value: s.hideInRecents,
                  onChanged: (v) {
                    Haptics.tap();
                    state.updateSettings(state.settings.copyWith(hideInRecents: v));
                  },
                ),
                Divider(height: 1, color: context.colors.outline.withValues(alpha: 0.2)),
                SettingTile(
                  icon: Icons.lock_clock_rounded,
                  title: 'Auto-lock',
                  subtitle: 'Locks after 2 minutes in the background when PIN lock is on',
                ),
              ],
            ),
          ),

          _Label('Reminders'),
          GlassCard(
            radius: 24,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _SwitchTile(
                  icon: Icons.notifications_active_rounded,
                  title: 'Bill reminders',
                  subtitle: 'Notify me when unpaid bills and recurring payments are due',
                  value: s.remindersEnabled,
                  onChanged: (v) => _toggleReminders(context, v),
                ),
                _SwitchTile(
                  icon: Icons.autorenew_rounded,
                  title: 'Auto-post recurring items',
                  subtitle: 'Post due subscriptions, bills and recurring income when Monee opens',
                  value: s.autoPostRecurring,
                  onChanged: (v) {
                    Haptics.tap();
                    state.updateSettings(state.settings.copyWith(autoPostRecurring: v));
                  },
                  last: true,
                ),
              ],
            ),
          ),

          _Label('Data'),
          GlassCard(
            radius: 24,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                SettingTile(
                  icon: Icons.auto_awesome_rounded,
                  title: 'Load demo data',
                  subtitle: 'Replace current data with a rich sample ledger',
                  iconColor: MoneeColors.indigo,
                  onTap: () => _loadDemo(context),
                ),
                Divider(height: 1, color: context.colors.outline.withValues(alpha: 0.2)),
                SettingTile(
                  icon: Icons.restart_alt_rounded,
                  title: 'Reset all data',
                  subtitle: 'Delete every account, transaction, budget and goal',
                  iconColor: MoneeColors.coral,
                  destructive: true,
                  onTap: () => _reset(context),
                ),
              ],
            ),
          ),

          _Label('About'),
          GlassCard(
            radius: 24,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const MoneeLogo(size: 46),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Monee', style: context.texts.titleMedium?.copyWith(fontFamily: 'Sora')),
                          Text('Version $kAppVersion · build $kAppBuild', style: context.texts.bodySmall?.copyWith(fontSize: 11.5)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SettingTile(
                  key: const Key('setting-share-app'),
                  icon: Icons.share_rounded,
                  iconColor: MoneeColors.mintDeep,
                  title: 'Share Monee',
                  subtitle: 'Tell friends about Monee and its website',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () {
                    Haptics.tap();
                    shareMoneeApp(context);
                  },
                ),
                const SizedBox(height: 10),
                SettingTile(
                  icon: Icons.system_update_rounded,
                  iconColor: context.colors.primary,
                  title: 'Check for updates',
                  subtitle: 'Look for a newer release and install it right here',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => showUpdateSheet(context),
                ),
                const SizedBox(height: 10),
                Text(
                  'Monee is a complete personal finance tracker: multi-currency accounts, budgets with category limits and rollover, savings and loan goals, recurring bills, smart title rules, templates, message parsing, rich insights and encrypted-at-rest exportable backups — designed with a layered glass interface, ambient light, rolling numbers and spring-driven navigation.',
                  style: context.texts.bodySmall?.copyWith(fontSize: 12, height: 1.5),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: const [
                    TagBadge(label: 'Offline SQLite', color: MoneeColors.mintDeep, icon: Icons.storage_rounded),
                    TagBadge(label: 'No ads', color: MoneeColors.sky, icon: Icons.block_rounded),
                    TagBadge(label: 'No accounts', color: MoneeColors.indigo, icon: Icons.cloud_off_rounded),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
      child: Text(text, style: context.texts.labelSmall),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool last;

  const _SwitchTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: context.colors.primary.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 19, color: context.colors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.texts.titleSmall),
                    const SizedBox(height: 2),
                    Text(subtitle, style: context.texts.bodySmall?.copyWith(fontSize: 11.5)),
                  ],
                ),
              ),
              Switch(
                value: value,
                onChanged: (v) {
                  Haptics.tap();
                  onChanged(v);
                },
              ),
            ],
          ),
        ),
        if (!last) Divider(height: 1, indent: 64, color: context.colors.outline.withValues(alpha: 0.18)),
      ],
    );
  }
}


String _scanPayAccountSummary(AppState state) {
  final s = state.settings;
  switch (s.scanPayAccountMode) {
    case kScanPayModeAsk:
      return 'Ask every time';
    case kScanPayModeFixed:
      final fixed = state.accountById(s.scanPayAccountId);
      return fixed == null ? 'Always use an account' : 'Always use ${fixed.name}';
    default:
      final remembered = state.accountById(s.scanPayLastAccountId);
      return remembered == null ? 'Last used' : 'Last used · ${remembered.name}';
  }
}

String _scanPayCategorySummary(AppState state) {
  final s = state.settings;
  switch (s.scanPayCategoryMode) {
    case kScanPayModeAsk:
      return 'Ask every time';
    case kScanPayModeFixed:
      final fixed = state.categoryById(s.scanPayCategoryId);
      return fixed == null ? 'Always use a category' : 'Always use ${fixed.name}';
    default:
      final remembered = state.categoryById(s.scanPayLastCategoryId);
      return remembered == null ? 'Last used' : 'Last used · ${remembered.name}';
  }
}

String _scanPayUpiAppSummary(AppState state) {
  final packageName = state.settings.defaultUpiAppPackage?.trim() ?? '';
  if (packageName.isEmpty) return 'Ask every time (system chooser)';
  final label = state.settings.defaultUpiAppLabel?.trim() ?? '';
  return 'Always use ${label.isEmpty ? packageName : label}';
}

class _ModeOption extends StatelessWidget {
  final IconData? icon;
  final Color? iconColor;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _ModeOption({
    this.icon,
    this.iconColor,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tint = iconColor ?? context.colors.primary;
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
                decoration: BoxDecoration(
                  color: icon == null
                      ? context.mutedSurface
                      : tint.withValues(alpha: iconColor == null ? 0.14 : 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon ?? Icons.tune_rounded,
                  size: 18,
                  color: icon == null ? context.colors.onSurfaceVariant : tint,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: context.texts.titleSmall?.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: context.texts.bodySmall?.copyWith(fontSize: 11.5)),
                  ],
                ),
              ),
              if (selected)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Icon(Icons.check_circle_rounded, size: 19, color: context.colors.primary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
