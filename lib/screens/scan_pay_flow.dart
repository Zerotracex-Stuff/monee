import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../data/upi.dart';
import '../data/upi_launcher.dart';
import '../theme/app_theme.dart';
import '../widgets/recede_route.dart';
import '../widgets/ui.dart';
import 'scan_pay_screen.dart';

const String _askUpiApp = '__ask__';

/// Opens the QR scanner, lets the person review the payment and hands off to
/// a UPI app, recording the expense automatically once the app opens. Returns
/// the recorded expense, or null if nothing was saved.
Future<Tx?> runScanPayFlow(BuildContext context) async {
  final state = context.read<AppState>();
  if (!state.settings.scanPayEnabled) return null;
  if (state.accounts.isEmpty) {
    showMoneeSnack(context, 'Add an account first to use Scan & pay', error: true);
    return null;
  }
  final request = await Navigator.of(context).push<UpiPaymentRequest>(
    RecedePageRoute<UpiPaymentRequest>(builder: (_) => const ScanPayScreen()),
  );
  if (request == null || !context.mounted) return null;
  final tx = await showGlassSheet<Tx>(
    context,
    (sheetContext) => ScanPaySheet(request: request),
    scrollable: false,
  );
  if (tx != null && context.mounted) {
    Haptics.success();
    showMoneeSnack(context, 'Payment recorded');
  }
  return tx;
}

/// Final review sheet for a scanned UPI QR.
///
/// Shows the parsed payee, locks the amount when the QR sets it, pre-fills
/// the configured account and category, lets the person attach an optional
/// receipt photo, then opens a UPI app. As soon as the app opens, the expense
/// is recorded as paid so the person can edit it later in Activity if needed.
class ScanPaySheet extends StatefulWidget {
  final UpiPaymentRequest request;

  /// Test hook that replaces the native UPI launch. Return true when a UPI
  /// app opened.
  final Future<bool> Function(String uri)? payHandler;

  const ScanPaySheet({
    super.key,
    required this.request,
    this.payHandler,
  });

  @override
  State<ScanPaySheet> createState() => _ScanPaySheetState();
}

class _ScanPaySheetState extends State<ScanPaySheet> {
  late final TextEditingController _titleController;
  final TextEditingController _amountController = TextEditingController();
  final FocusNode _amountFocus = FocusNode();

  bool _initialized = false;
  String? _accountId;
  String? _categoryId;
  String? _photoPath;
  bool _paying = false;
  bool _saving = false;
  String? _launchedUri;
  String? _launchedPackage;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.request.suggestedTitle);
    if (widget.request.hasFixedAmount) {
      _amountController.text = widget.request.amount!.toStringAsFixed(2);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _recoverLostPhoto());
  }

  /// Android can destroy the activity while the camera is open. Ask the picker
  /// for the photo it captured so the receipt is not lost when we come back.
  Future<void> _recoverLostPhoto() async {
    try {
      final response = await ImagePicker().retrieveLostData();
      final file = response.file;
      if (response.isEmpty || file == null || !mounted) return;
      setState(() => _photoPath = file.path);
    } catch (_) {
      // No pending capture, or the picker is unavailable.
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final state = context.read<AppState>();
    final request = widget.request;
    final rememberedTitle = state.scanPayRememberedTitle(request.payeeAddress)?.trim() ?? '';
    if (rememberedTitle.isNotEmpty) _titleController.text = rememberedTitle;
    _accountId = state.scanPayDefaultAccountId();
    _categoryId = state.scanPayDefaultCategoryId(payeeAddress: request.payeeAddress);
    if (!request.hasFixedAmount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _paying || _saving) return;
        _amountFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _amountFocus.dispose();
    super.dispose();
  }

  double? get _amountValue {
    if (widget.request.hasFixedAmount) return widget.request.amount;
    final parsed = double.tryParse(_amountController.text.replaceAll(',', '').trim());
    if (parsed == null || !parsed.isFinite || parsed <= 0) return null;
    final rounded = (parsed * 100).round() / 100;
    return rounded > 0 ? rounded : null;
  }

  String _effectiveTitle() {
    final typed = _titleController.text.trim();
    return typed.isEmpty ? widget.request.suggestedTitle : typed;
  }

  double _ledgerAmount(AppState state, double amount, Account account) {
    if (account.currency == 'INR') return amount;
    return double.parse(state.convert(amount, 'INR', account.currency).toStringAsFixed(2));
  }

  Future<void> _pay() async {
    if (_paying || _saving) return;
    final state = context.read<AppState>();
    final amount = _amountValue;
    final account = state.accountById(_accountId);
    final category = state.categoryById(_categoryId);
    final categoryValid = category != null && state.scanPayCategories.any((c) => c.id == category!.id);

    if (amount == null) {
      Haptics.error();
      showMoneeSnack(context, 'Enter an amount greater than zero', error: true);
      return;
    }
    if (account == null) {
      Haptics.error();
      showMoneeSnack(context, 'Choose an account to pay from', error: true);
      return;
    }
    if (!categoryValid) {
      Haptics.error();
      showMoneeSnack(context, 'Choose a category for this payment', error: true);
      return;
    }
    // A short balance is only an advisory warning: the user may be in a hurry
    // or have income not entered yet, so the payment is still allowed and the
    // account balance simply goes negative.

    final String uri;
    try {
      uri = buildUpiPayUri(
        widget.request,
        amount: amount,
        note: _effectiveTitle(),
      );
    } catch (_) {
      Haptics.error();
      showMoneeSnack(context, 'This payment link is not valid', error: true);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _paying = true;
      _launchedUri = uri;
      _launchedPackage = state.settings.defaultUpiAppPackage;
    });

    if (widget.payHandler != null) {
      bool opened = false;
      try {
        opened = await widget.payHandler!(uri);
      } catch (_) {
        opened = false;
      }
      if (!mounted) return;
      if (!opened) {
        setState(() => _paying = false);
        Haptics.error();
        showMoneeSnack(context, 'Could not open a UPI app. Please try again.', error: true);
        return;
      }
    } else {
      final outcome = await UpiLauncher.openUpiPay(
        uri,
        packageName: state.settings.defaultUpiAppPackage,
      );
      if (!mounted) return;
      if (outcome != UpiLaunchOutcome.started) {
        setState(() => _paying = false);
        Haptics.error();
        showMoneeSnack(context, upiLaunchErrorMessage(outcome), error: true);
        return;
      }
    }

    // The UPI app opened: record the expense as paid straight away. If the
    // payment did not go through, the entry can be edited or removed in
    // Activity.
    await _record();
  }

  Future<void> _record() async {
    if (_saving) return;
    final state = context.read<AppState>();
    final amount = _amountValue;
    final account = state.accountById(_accountId);
    final category = state.categoryById(_categoryId);
    final categoryValid = category != null && state.scanPayCategories.any((c) => c.id == category!.id);

    if (amount == null || account == null || category == null || !categoryValid) {
      Haptics.error();
      showMoneeSnack(context, 'Payment details are no longer valid', error: true);
      setState(() => _paying = false);
      return;
    }

    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final ledgerAmount = _ledgerAmount(state, amount, account);
      final title = _effectiveTitle();
      final payee = widget.request.displayPayeeName;
      final notes = <String>[
        'Paid ${formatInr(amount)} to $payee (${widget.request.payeeAddress}) via UPI',
        if (widget.request.transactionReference != null)
          'Ref ${widget.request.transactionReference}',
        if (widget.request.note.trim().isNotEmpty &&
            widget.request.note.trim().toLowerCase() != title.toLowerCase())
          'Note: ${widget.request.note.trim()}',
      ];
      final id = state.newId();
      String? photo = _photoPath;
      if (photo != null && photo.trim().isNotEmpty) {
        try {
          photo = await state.persistPhoto(photo, id);
        } catch (_) {
          photo = _photoPath;
        }
      }
      if (photo != null && photo.isEmpty) photo = null;
      final tx = Tx(
        id: id,
        title: title,
        amount: -ledgerAmount,
        categoryId: category.id,
        accountId: account.id,
        note: notes.join(' · '),
        date: now,
        createdAt: now,
        updatedAt: now,
        isPaid: true,
        type: TxType.expense,
        recurrence: Recurrence.none,
        interval: 1,
        photoPath: photo,
        goalContribution: false,
      );
      await state.saveTransaction(tx);
      final launchedUri = _launchedUri;
      if (launchedUri != null) {
        try {
          await state.registerUpiAttempt(
            txId: id,
            uri: launchedUri,
            packageName: _launchedPackage,
          );
        } catch (_) {
          // The expense is recorded; without the attempt the row simply has
          // no inline Retry / Cancel.
        }
      }
      try {
        await state.rememberScanPayChoice(account.id, category.id);
        await state.rememberScanPayPayee(
          payeeAddress: widget.request.payeeAddress,
          categoryId: category.id,
          title: title,
        );
      } catch (_) {
        // The payment is already recorded; failing to remember the default is
        // not worth interrupting the person for.
      }
      if (!mounted) return;
      Haptics.success();
      Navigator.of(context).pop(tx);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _paying = false;
      });
      Haptics.error();
      showMoneeSnack(context, 'Something went wrong while recording the payment', error: true);
    }
  }

  Future<void> _pickImage() async {
    if (_paying || _saving) return;
    final source = await showGlassSheet<ImageSource>(context, (sheetContext) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHeader(
            title: 'Receipt photo',
            subtitle: 'Take a photo now or choose one from your gallery.',
          ),
          _PickerOption(
            icon: Icons.photo_camera_rounded,
            color: MoneeColors.mintDeep,
            title: 'Take photo',
            subtitle: 'Open the camera and snap the receipt',
            selected: false,
            onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
          ),
          const SizedBox(height: 8),
          _PickerOption(
            icon: Icons.photo_library_rounded,
            color: MoneeColors.indigo,
            title: 'Choose from gallery',
            subtitle: 'Pick a photo from your library',
            selected: false,
            onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
          ),
        ],
      );
    });
    if (source == null || !mounted) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 82,
      );
      if (picked == null || !mounted) return;
      setState(() => _photoPath = picked.path);
      Haptics.tap();
    } catch (_) {
      if (!mounted) return;
      showMoneeSnack(
        context,
        source == ImageSource.camera ? 'Could not open the camera' : 'Could not open the photo picker',
        error: true,
      );
    }
  }

  String _upiAppLabel(AppState state) {
    final packageName = state.settings.defaultUpiAppPackage?.trim() ?? '';
    if (packageName.isEmpty) return 'Ask every time';
    final label = state.settings.defaultUpiAppLabel?.trim() ?? '';
    return label.isEmpty ? packageName : label;
  }

  Future<void> _pickUpiApp() async {
    if (_paying || _saving) return;
    final state = context.read<AppState>();
    final apps = await UpiLauncher.listUpiApps();
    if (!mounted) return;
    final current = state.settings.defaultUpiAppPackage;
    final picked = await showGlassSheet<String>(
      context,
      (sheetContext) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHeader(
              title: 'UPI app',
              subtitle: 'Open a specific UPI app directly, or let Android show the chooser each time.',
            ),
            _PickerOption(
              icon: Icons.apps_rounded,
              color: MoneeColors.mintDeep,
              title: 'Ask every time',
              subtitle: 'Android shows installed UPI apps to choose from',
              selected: current == null || current.isEmpty,
              onTap: () => Navigator.of(sheetContext).pop(_askUpiApp),
            ),
            const SizedBox(height: 8),
            if (apps.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'No UPI apps found on this phone yet. Monee will use Android’s app chooser.',
                  style: sheetContext.texts.bodySmall,
                ),
              )
            else
              for (final app in apps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _PickerOption(
                    icon: Icons.account_balance_wallet_rounded,
                    color: MoneeColors.indigo,
                    title: app.label,
                    subtitle: app.packageName,
                    selected: current == app.packageName,
                    onTap: () => Navigator.of(sheetContext).pop(app.packageName),
                  ),
                ),
            const SizedBox(height: 4),
            SoftButton(
              label: 'Cancel',
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        );
      },
    );
    if (picked == null || !mounted) return;
    final latest = state.settings;
    if (picked == _askUpiApp) {
      await state.updateSettings(latest.copyWith(
        defaultUpiAppPackage: null,
        defaultUpiAppLabel: null,
      ));
      return;
    }
    UpiAppInfo? chosen;
    for (final app in apps) {
      if (app.packageName == picked) {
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

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return PopScope(
      canPop: !_saving,
      child: _buildDetails(context, state),
    );
  }

  Widget _payeeHeader(BuildContext context) {
    final request = widget.request;
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: MoneeColors.mint.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.storefront_rounded, color: MoneeColors.mint, size: 19),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                request.displayPayeeName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.texts.titleSmall?.copyWith(
                  color: MoneeColors.heroInkText,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                request.maskedPayeeAddress,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.texts.bodySmall?.copyWith(
                  color: MoneeColors.heroInkText.withValues(alpha: 0.56),
                  fontFamily: 'Sora',
                  fontSize: 10.5,
                  height: 1.2,
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDetails(BuildContext context, AppState state) {
    final request = widget.request;
    final fixed = request.hasFixedAmount;
    final amount = _amountValue;
    final accounts = state.scanPayAccounts;
    final categories = state.scanPayCategories;
    final account = state.accountById(_accountId);
    final category = state.categoryById(_categoryId);
    final categoryValid = category != null && categories.any((c) => c.id == category!.id);
    final balance = account != null ? state.accountBalance(account.id) : null;
    final ledgerAmount = amount != null && account != null
        ? _ledgerAmount(state, amount, account)
        : null;
    final remaining = balance != null && ledgerAmount != null ? balance - ledgerAmount : null;
    final insufficient = remaining != null && remaining < 0;
    final canPay = !_paying && !_saving && amount != null && account != null && categoryValid;
    final missingChoice = account == null || !categoryValid;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    const amountStyle = TextStyle(
      fontFamily: 'Sora',
      fontSize: 32,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.5,
      height: 1.1,
      color: MoneeColors.heroInkText,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            key: const Key('scan-pay-scroll'),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Confirm payment',
                        style: context.texts.titleLarge?.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: 'Close',
                      child: Material(
                        color: context.mutedSurface,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: _saving ? null : () => Navigator.of(context).maybePop(),
                          child: SizedBox(
                            width: 32,
                            height: 32,
                            child: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: context.colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 13, 14, 11),
                  decoration: BoxDecoration(
                    color: MoneeColors.heroInk,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _payeeHeader(context),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Container(
                          height: 1,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      if (fixed)
                        Row(
                          children: [
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  formatInr(request.amount!),
                                  style: amountStyle,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.lock_rounded,
                                size: 15,
                                color: MoneeColors.mint,
                              ),
                            ),
                          ],
                        )
                      else
                        Row(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Text(
                                '₹',
                                style: amountStyle.copyWith(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w500,
                                  color: MoneeColors.heroInkText.withValues(alpha: 0.55),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: TextField(
                                key: const Key('scan-pay-amount'),
                                controller: _amountController,
                                focusNode: _amountFocus,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                inputFormatters: [_TwoDecimalFormatter()],
                                cursorColor: MoneeColors.mint,
                                onChanged: (_) => setState(() {}),
                                style: amountStyle,
                                decoration: InputDecoration(
                                  hintText: '0.00',
                                  hintStyle: amountStyle.copyWith(
                                    color: MoneeColors.heroInkText.withValues(alpha: 0.28),
                                  ),
                                  filled: false,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(vertical: 3),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 5),
                      Text(
                        fixed
                            ? 'Amount set by this QR'
                            : 'Enter the amount to pay in INR',
                        style: context.texts.bodySmall?.copyWith(
                          color: MoneeColors.heroInkText.withValues(alpha: 0.58),
                          fontSize: 10.5,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  key: const Key('scan-pay-title'),
                  child: TextField(
                    controller: _titleController,
                    maxLength: 80,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                    style: context.texts.bodyMedium?.copyWith(
                      color: context.colors.onSurface,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                    decoration: InputDecoration(
                      hintText: 'What is this payment for?',
                      hintStyle: context.texts.bodyMedium?.copyWith(
                        color: context.colors.onSurfaceVariant.withValues(alpha: 0.75),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                      prefixIcon: Icon(
                        Icons.edit_note_rounded,
                        size: 19,
                        color: context.colors.onSurfaceVariant,
                      ),
                      prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                      counterText: '',
                      filled: true,
                      fillColor: context.softSurface,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: context.hairline),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: context.hairline),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: context.colors.primary, width: 1.4),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _SectionHeader(
                  icon: Icons.account_balance_wallet_rounded,
                  label: 'Account',
                  trailing: account == null ? null : '${account.name} · ${account.currency}',
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 46,
                  child: accounts.isEmpty
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Add an account first to pay with UPI.',
                            style: context.texts.bodySmall,
                          ),
                        )
                      : ListView.separated(
                          key: const Key('scan-pay-account-strip'),
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.zero,
                          clipBehavior: Clip.none,
                          itemCount: accounts.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final item = accounts[index];
                            return _AccountOption(
                              key: Key('scan-pay-account-${item.id}'),
                              account: item,
                              balance: state.accountBalance(item.id),
                              balanceText: state.money(
                                state.accountBalance(item.id),
                                currency: item.currency,
                              ),
                              selected: item.id == _accountId,
                              onTap: () {
                                Haptics.tap();
                                setState(() => _accountId = item.id);
                              },
                            );
                          },
                        ),
                ),
                const SizedBox(height: 10),
                _SectionHeader(
                  icon: Icons.category_rounded,
                  label: 'Category',
                  trailing: categoryValid ? category!.name : null,
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 34,
                  child: categories.isEmpty
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Add an expense category first.',
                            style: context.texts.bodySmall,
                          ),
                        )
                      : ListView.separated(
                          key: const Key('scan-pay-category-strip'),
                          scrollDirection: Axis.horizontal,
                          padding: EdgeInsets.zero,
                          clipBehavior: Clip.none,
                          itemCount: categories.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final item = categories[index];
                            return _CategoryOption(
                              key: Key('scan-pay-category-${item.id}'),
                              label: item.name,
                              icon: iconFor(item.icon),
                              color: Color(item.color),
                              selected: item.id == _categoryId,
                              onTap: () {
                                Haptics.tap();
                                setState(() => _categoryId = item.id);
                              },
                            );
                          },
                        ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _ChoiceRow(
                        key: const Key('scan-pay-upi-app'),
                        icon: Icons.open_in_new_rounded,
                        iconColor: context.colors.primary,
                        label: 'UPI app',
                        value: _upiAppLabel(state),
                        selected: (state.settings.defaultUpiAppPackage ?? '').trim().isNotEmpty,
                        onTap: _pickUpiApp,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ReceiptRow(
                        key: const Key('scan-pay-receipt'),
                        photoPath: _photoPath,
                        onPick: _pickImage,
                        onRemove: () => setState(() => _photoPath = null),
                      ),
                    ),
                  ],
                ),
                if (missingChoice)
                  Padding(
                    padding: const EdgeInsets.only(top: 7, left: 2, right: 2),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 13,
                          color: context.colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            account == null && !categoryValid
                                ? 'Choose an account and category to continue.'
                                : account == null
                                    ? 'Choose an account to continue.'
                                    : 'Choose a category to continue.',
                            style: context.texts.bodySmall?.copyWith(fontSize: 10.5, height: 1.2),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (account != null && account.currency != 'INR' && amount != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 7, left: 2, right: 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.currency_exchange_rounded,
                          size: 13,
                          color: context.colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Pays ${formatInr(amount)} · records as ${state.money(ledgerAmount!, currency: account.currency)} in ${account.name}',
                            style: context.texts.bodySmall?.copyWith(fontSize: 10.5, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (account != null && amount != null && remaining != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: _BalancePreview(
                      key: const Key('scan-pay-balance-preview'),
                      accountName: account.name,
                      currency: account.currency,
                      balance: balance!,
                      remaining: remaining,
                      insufficient: insufficient,
                      state: state,
                    ),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 6, 16, 10 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SwipeToPay(
                key: const Key('scan-pay-swipe'),
                label: insufficient
                    ? 'Swipe to pay ${formatInr(amount!)} anyway'
                    : amount != null
                        ? 'Swipe to pay ${formatInr(amount)}'
                        : 'Swipe to pay',
                loadingLabel: 'Opening UPI app…',
                danger: insufficient,
                enabled: canPay,
                loading: _paying || _saving,
                onConfirmed: _pay,
              ),
              const SizedBox(height: 5),
              Text(
                'Finishes in your UPI app · recorded when it opens',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: context.texts.bodySmall?.copyWith(
                  fontSize: 10.5,
                  height: 1.2,
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? trailing;

  const _SectionHeader({required this.icon, required this.label, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: context.colors.onSurfaceVariant),
        const SizedBox(width: 6),
        Text(
          label,
          style: context.texts.labelSmall?.copyWith(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
            color: context.colors.onSurfaceVariant,
          ),
        ),
        const Spacer(),
        if (trailing != null)
          Flexible(
            child: Text(
              trailing!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: context.texts.labelMedium?.copyWith(
                fontSize: 12,
                color: context.colors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

class _AccountOption extends StatelessWidget {
  final Account account;
  final double balance;
  final String balanceText;
  final bool selected;
  final VoidCallback onTap;

  const _AccountOption({
    super.key,
    required this.account,
    required this.balance,
    required this.balanceText,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = Color(account.color);
    return Semantics(
      button: true,
      selected: selected,
      label: '${account.name} ${account.currency} $balanceText',
      child: SizedBox(
        width: 112,
        child: Material(
          color: selected
              ? color.withValues(alpha: context.isDark ? 0.20 : 0.10)
              : context.softSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(23),
            side: BorderSide(
              color: selected ? color.withValues(alpha: 0.68) : context.hairline,
              width: selected ? 1.3 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(iconFor(account.icon), size: 13, color: color),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          account.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.texts.labelSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: 10.5,
                            height: 1.2,
                            letterSpacing: 0,
                          ),
                        ),
                        const SizedBox(height: 1),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            balanceText,
                            maxLines: 1,
                            style: context.texts.titleSmall?.copyWith(
                              fontFamily: 'Sora',
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                              height: 1.15,
                              letterSpacing: -0.1,
                              color: balance < 0 ? MoneeColors.coral : context.colors.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    Padding(
                      padding: const EdgeInsets.only(left: 3),
                      child: Icon(Icons.check_circle_rounded, size: 13, color: color),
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

class _CategoryOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryOption({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: SizedBox(
        height: 34,
        child: Material(
          color: selected
              ? color.withValues(alpha: context.isDark ? 0.24 : 0.13)
              : context.softSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
            side: BorderSide(
              color: selected ? color.withValues(alpha: 0.70) : context.hairline,
              width: selected ? 1.2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 14.5, color: color),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.texts.labelSmall?.copyWith(
                      fontSize: 11.5,
                      height: 1.15,
                      letterSpacing: 0,
                      color: selected ? context.colors.onSurface : context.colors.onSurfaceVariant,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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

class _BalancePreview extends StatelessWidget {
  final String accountName;
  final String currency;
  final double balance;
  final double remaining;
  final bool insufficient;
  final AppState state;

  const _BalancePreview({
    super.key,
    required this.accountName,
    required this.currency,
    required this.balance,
    required this.remaining,
    required this.insufficient,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final accent = insufficient ? MoneeColors.coral : context.colors.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: insufficient
            ? MoneeColors.coral.withValues(alpha: context.isDark ? 0.16 : 0.09)
            : context.mutedSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: insufficient ? MoneeColors.coral.withValues(alpha: 0.45) : context.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                insufficient ? Icons.warning_amber_rounded : Icons.account_balance_wallet_outlined,
                size: 15,
                color: accent,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  insufficient ? 'Not enough money in $accountName' : 'Balance after payment',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.texts.labelMedium?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: insufficient ? MoneeColors.coral : context.colors.onSurface,
                  ),
                ),
              ),
              if (!insufficient)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    state.money(remaining, currency: currency),
                    key: const Key('scan-pay-remaining'),
                    style: context.texts.titleSmall?.copyWith(
                      fontFamily: 'Sora',
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: context.colors.onSurface,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.only(left: 22),
            child: Text(
              insufficient
                  ? 'Short by ${state.money(-remaining, currency: currency)} — you can still pay; the balance will go negative.'
                  : '${state.money(balance, currency: currency)} available now in $accountName',
              key: insufficient ? const Key('scan-pay-shortfall') : null,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.texts.bodySmall?.copyWith(
                fontSize: 10.5,
                height: 1.3,
                color: insufficient ? MoneeColors.coral : context.colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SwipeToPay extends StatefulWidget {
  final String label;
  final String loadingLabel;
  final bool enabled;
  final bool loading;

  /// Switches the mint accents to red: shown when the account is short and the
  /// payment is only allowed as an advisory warning.
  final bool danger;
  final VoidCallback onConfirmed;

  const _SwipeToPay({
    super.key,
    required this.label,
    required this.loadingLabel,
    required this.enabled,
    required this.loading,
    this.danger = false,
    required this.onConfirmed,
  });

  @override
  State<_SwipeToPay> createState() => _SwipeToPayState();
}

class _SwipeToPayState extends State<_SwipeToPay> {
  double _drag = 0;
  bool _triggered = false;

  @override
  void didUpdateWidget(covariant _SwipeToPay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((!widget.loading && oldWidget.loading) || !widget.enabled) {
      _drag = 0;
      _triggered = false;
    }
  }

  void _update(double delta, double maxDrag) {
    if (!widget.enabled || widget.loading || maxDrag <= 0) return;
    setState(() {
      _drag = (_drag + delta / maxDrag).clamp(0.0, 1.0);
    });
  }

  void _end(DragEndDetails details, double maxDrag) {
    if (!widget.enabled || widget.loading) {
      setState(() {
        _drag = 0;
        _triggered = false;
      });
      return;
    }
    if (_drag >= 0.82 && !_triggered) {
      setState(() {
        _drag = 1;
        _triggered = true;
      });
      Haptics.medium();
      widget.onConfirmed();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.loading && _triggered) {
          setState(() {
            _drag = 0;
            _triggered = false;
          });
        }
      });
    } else if (!_triggered) {
      setState(() => _drag = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && !widget.loading;
    final dark = context.isDark;
    final glow = widget.loading ? 1.0 : _drag;
    final glowStrength = (widget.enabled || widget.loading) ? 1.0 : 0.2;
    final trackRadius = BorderRadius.circular(29);
    final shellRadius = BorderRadius.circular(34);
    final accent = widget.danger ? MoneeColors.coral : MoneeColors.mint;
    final labelColor =
        widget.danger ? const Color(0xFFFF9A90) : MoneeColors.heroInkText;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      opacity: widget.enabled || widget.loading ? 1 : 0.56,
      child: Semantics(
        button: true,
        enabled: active,
        label: widget.loading ? widget.loadingLabel : widget.label,
        hint: 'Swipe right to pay',
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: shellRadius,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.42 : 0.14),
                blurRadius: 24,
                spreadRadius: -6,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: accent.withValues(alpha: (0.12 + 0.30 * glow) * glowStrength),
                blurRadius: 22 + 18 * glow,
                spreadRadius: 1 + 3 * glow,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: shellRadius,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: dark
                      ? MoneeColors.heroInk.withValues(alpha: 0.78)
                      : Colors.white.withValues(alpha: 0.80),
                  borderRadius: shellRadius,
                  border: Border.all(
                    color: dark
                        ? Colors.white.withValues(alpha: 0.14)
                        : Colors.white.withValues(alpha: 0.92),
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const height = 58.0;
                    const pad = 4.0;
                    const thumb = 50.0;
                    final maxDrag =
                        (constraints.maxWidth - thumb - pad * 2).clamp(0.0, double.infinity);
                    final offset = _drag * maxDrag;
                    final snapDuration =
                        _drag > 0 && _drag < 1 ? Duration.zero : const Duration(milliseconds: 200);
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragUpdate: (details) => _update(details.primaryDelta ?? 0, maxDrag),
                      onHorizontalDragEnd: (details) => _end(details, maxDrag),
                      child: SizedBox(
                        height: height,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: trackRadius,
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [Color(0xFF23282D), MoneeColors.heroInk],
                                  ),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.09),
                                  ),
                                ),
                              ),
                            ),
                            AnimatedPositioned(
                              duration: snapDuration,
                              curve: Curves.easeOutCubic,
                              left: 0,
                              top: 0,
                              bottom: 0,
                              width: pad + thumb + offset,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: trackRadius,
                                  gradient: LinearGradient(
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                    colors: [
                                      accent.withValues(alpha: 0.14 + 0.10 * glow),
                                      accent.withValues(alpha: 0.24 + 0.28 * glow),
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: accent.withValues(alpha: 0.18 * glow),
                                      blurRadius: 18,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: trackRadius,
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Colors.white.withValues(alpha: 0.10),
                                        Colors.white.withValues(alpha: 0.02),
                                        Colors.white.withValues(alpha: 0.0),
                                      ],
                                      stops: const [0.0, 0.45, 0.75],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: thumb + 14, right: thumb + 2),
                              child: Text(
                                widget.loading ? widget.loadingLabel : widget.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: context.texts.labelLarge?.copyWith(
                                  color: labelColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  letterSpacing: -0.1,
                                ),
                              ),
                            ),
                            AnimatedPositioned(
                              duration: snapDuration,
                              curve: Curves.easeOutCubic,
                              left: pad + offset,
                              top: pad,
                              width: thumb,
                              height: thumb,
                              child: Container(
                                key: const Key('scan-pay-swipe-thumb'),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: accent,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.52),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: accent.withValues(alpha: 0.32 + 0.38 * glow),
                                      blurRadius: 12 + 12 * glow,
                                      spreadRadius: 0.5,
                                    ),
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.24),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: widget.loading
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            color: MoneeColors.heroInk,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 21,
                                          color: MoneeColors.heroInk,
                                        ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  final String? photoPath;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  const _ReceiptRow({
    super.key,
    required this.photoPath,
    required this.onPick,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photoPath != null;
    return Material(
      color: context.softSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: context.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () {
                Haptics.tap();
                onPick();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: MoneeColors.indigo.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: hasPhoto
                          ? Image.file(
                              File(photoPath!),
                              width: 28,
                              height: 28,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(
                                Icons.broken_image_rounded,
                                size: 15,
                                color: MoneeColors.indigo,
                              ),
                            )
                          : const Icon(
                              Icons.receipt_long_rounded,
                              size: 15,
                              color: MoneeColors.indigo,
                            ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Receipt',
                            style: context.texts.bodySmall?.copyWith(
                              fontSize: 10,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            hasPhoto ? 'Photo attached' : 'Add receipt photo',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.texts.titleSmall?.copyWith(
                              fontSize: 11.5,
                              height: 1.2,
                              color: hasPhoto
                                  ? context.colors.onSurface
                                  : context.colors.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!hasPhoto)
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: context.colors.onSurfaceVariant.withValues(alpha: 0.7),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (hasPhoto)
            Semantics(
              button: true,
              label: 'Remove photo',
              child: InkWell(
                key: const Key('scan-pay-receipt-remove'),
                onTap: () {
                  Haptics.tap();
                  onRemove();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final bool selected;
  final VoidCallback onTap;

  const _ChoiceRow({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.softSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: context.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Haptics.tap();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 15, color: iconColor),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: context.texts.bodySmall?.copyWith(fontSize: 10, height: 1.15),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.titleSmall?.copyWith(
                        fontSize: 11.5,
                        height: 1.2,
                        color: selected ? context.colors.onSurface : context.colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerOption extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _PickerOption({
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? color.withValues(alpha: context.isDark ? 0.16 : 0.09) : context.softSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        side: BorderSide(color: selected ? color.withValues(alpha: 0.45) : context.hairline),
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
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 19, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.titleSmall?.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                      ),
                    ],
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

class _TwoDecimalFormatter extends TextInputFormatter {
  static final RegExp _pattern = RegExp(r'^\d{0,9}(\.\d{0,2})?$');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.isEmpty) return newValue;
    return _pattern.hasMatch(newValue.text) ? newValue : oldValue;
  }
}
