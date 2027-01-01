import 'dart:io';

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
    setState(() => _paying = true);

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
      final converted = account.currency == 'INR'
          ? amount
          : state.convert(amount, 'INR', account.currency);
      final ledgerAmount = double.parse(converted.toStringAsFixed(2));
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

  Future<void> _pickAccount() async {
    if (_paying || _saving) return;
    final state = context.read<AppState>();
    final accounts = state.scanPayAccounts;
    final picked = await showGlassSheet<String>(
      context,
      (sheetContext) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHeader(
              title: 'Choose account',
              subtitle: 'This payment is recorded against the selected account.',
            ),
            if (accounts.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text('Add an account first to pay with UPI.', style: sheetContext.texts.bodySmall),
              )
            else
              for (final account in accounts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _PickerOption(
                    icon: iconFor(account.icon),
                    color: Color(account.color),
                    title: account.name,
                    subtitle:
                        '${account.currency} · ${state.money(state.accountBalance(account.id), currency: account.currency)}',
                    selected: account.id == _accountId,
                    onTap: () => Navigator.of(sheetContext).pop(account.id),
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
    setState(() => _accountId = picked);
  }

  Future<void> _pickCategory() async {
    if (_paying || _saving) return;
    final state = context.read<AppState>();
    final categories = state.scanPayCategories;
    final picked = await showGlassSheet<String>(
      context,
      (sheetContext) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHeader(
              title: 'Choose category',
              subtitle: 'Pick where this payment belongs in your budget and insights.',
            ),
            if (categories.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text('Add an expense category first.', style: sheetContext.texts.bodySmall),
              )
            else
              for (final category in categories)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _PickerOption(
                    icon: iconFor(category.icon),
                    color: Color(category.color),
                    title: category.name,
                    selected: category.id == _categoryId,
                    onTap: () => Navigator.of(sheetContext).pop(category.id),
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
    setState(() => _categoryId = picked);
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

  Widget _payeeHeader(BuildContext context, {bool compact = false}) {
    final request = widget.request;
    return Row(
      children: [
        Container(
          width: compact ? 42 : 48,
          height: compact ? 42 : 48,
          decoration: BoxDecoration(
            color: MoneeColors.mint.withValues(alpha: context.isDark ? 0.18 : 0.14),
            borderRadius: BorderRadius.circular(compact ? 14 : 16),
          ),
          child: const Icon(Icons.storefront_rounded, color: MoneeColors.mintDeep, size: 23),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                request.displayPayeeName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.texts.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                request.maskedPayeeAddress,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.texts.bodySmall?.copyWith(
                  fontFamily: 'Sora',
                  fontSize: 11.5,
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
    final account = state.accountById(_accountId);
    final category = state.categoryById(_categoryId);
    final categoryValid = category != null && state.scanPayCategories.any((c) => c.id == category!.id);
    final canPay = !_paying && !_saving && amount != null && account != null && categoryValid;
    final missingChoice = account == null || !categoryValid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetHeader(
          title: 'Confirm payment',
          subtitle: 'Check the details before opening your UPI app.',
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.mutedSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.hairline),
          ),
          child: _payeeHeader(context),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(
            color: MoneeColors.heroInk,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'AMOUNT',
                    style: context.texts.labelSmall?.copyWith(
                      color: MoneeColors.heroInkText.withValues(alpha: 0.52),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    fixed ? Icons.lock_rounded : Icons.edit_rounded,
                    size: 13,
                    color: MoneeColors.heroInkText.withValues(alpha: 0.55),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    fixed ? 'Set by QR' : 'You enter amount',
                    style: context.texts.labelSmall?.copyWith(
                      color: MoneeColors.heroInkText.withValues(alpha: 0.6),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (fixed)
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatInr(request.amount!),
                          style: const TextStyle(
                            fontFamily: 'Sora',
                            fontSize: 38,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.6,
                            color: MoneeColors.heroInkText,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.lock_rounded, size: 17, color: MoneeColors.mint),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '₹',
                        style: context.texts.headlineMedium?.copyWith(
                          fontFamily: 'Sora',
                          fontSize: 26,
                          fontWeight: FontWeight.w500,
                          color: MoneeColors.heroInkText.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const Key('scan-pay-amount'),
                        controller: _amountController,
                        focusNode: _amountFocus,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [_TwoDecimalFormatter()],
                        cursorColor: MoneeColors.mint,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(
                          fontFamily: 'Sora',
                          fontSize: 36,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.6,
                          color: MoneeColors.heroInkText,
                        ),
                        decoration: InputDecoration(
                          hintText: '0.00',
                          hintStyle: const TextStyle(
                            fontFamily: 'Sora',
                            fontSize: 36,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.6,
                            color: Color(0x55F5F3EE),
                          ),
                          filled: false,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 6),
              Text(
                fixed
                    ? 'Amount set by this QR'
                    : 'Enter the amount to pay in INR',
                style: context.texts.bodySmall?.copyWith(
                  color: MoneeColors.heroInkText.withValues(alpha: 0.58),
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        MoneeTextField(
          key: const Key('scan-pay-title'),
          controller: _titleController,
          label: 'Title',
          hint: 'What is this payment for?',
          icon: Icons.edit_note_rounded,
          maxLength: 80,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        _ChoiceRow(
          key: const Key('scan-pay-account'),
          icon: account == null ? Icons.account_balance_wallet_rounded : iconFor(account.icon),
          iconColor: account == null ? context.colors.onSurfaceVariant : Color(account.color),
          label: 'Account',
          value: account == null ? 'Choose account' : '${account.name} · ${account.currency}',
          selected: account != null,
          onTap: _pickAccount,
        ),
        const SizedBox(height: 10),
        _ChoiceRow(
          key: const Key('scan-pay-category'),
          icon: category == null ? Icons.category_rounded : iconFor(category.icon),
          iconColor: category == null ? context.colors.onSurfaceVariant : Color(category.color),
          label: 'Category',
          value: categoryValid ? category!.name : 'Choose category',
          selected: categoryValid,
          onTap: _pickCategory,
        ),
        const SizedBox(height: 10),
        _ChoiceRow(
          key: const Key('scan-pay-upi-app'),
          icon: Icons.open_in_new_rounded,
          iconColor: MoneeColors.mintDeep,
          label: 'UPI app',
          value: _upiAppLabel(state),
          selected: (state.settings.defaultUpiAppPackage ?? '').trim().isNotEmpty,
          onTap: _pickUpiApp,
        ),
        const SizedBox(height: 10),
        _ReceiptRow(
          key: const Key('scan-pay-receipt'),
          photoPath: _photoPath,
          onPick: _pickImage,
          onRemove: () => setState(() => _photoPath = null),
        ),
        if (missingChoice)
          Padding(
            padding: const EdgeInsets.only(top: 10, left: 4, right: 4),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 15, color: context.colors.onSurfaceVariant),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    account == null && !categoryValid
                        ? 'Choose an account and category to continue.'
                        : account == null
                            ? 'Choose an account to continue.'
                            : 'Choose a category to continue.',
                    style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ),
        if (account != null && account.currency != 'INR' && amount != null)
          Padding(
            padding: const EdgeInsets.only(top: 10, left: 4, right: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.currency_exchange_rounded, size: 15, color: context.colors.onSurfaceVariant),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Pays ${formatInr(amount)} · records as ${state.money(state.convert(amount, 'INR', account.currency), currency: account.currency)} in ${account.name}',
                    style: context.texts.bodySmall?.copyWith(fontSize: 11.5, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 18),
        GradientButton(
          key: const Key('scan-pay-pay-button'),
          label: _paying
              ? 'Opening UPI app…'
              : (amount != null ? 'Pay ${formatInr(amount)} with UPI app' : 'Pay with UPI app'),
          icon: _paying ? null : Icons.open_in_new_rounded,
          loading: _paying,
          onPressed: canPay ? _pay : null,
        ),
        const SizedBox(height: 10),
        Text(
          'You’ll finish in your UPI app. Monee records it as paid when the app opens — edit or remove it in Activity if the payment didn’t go through.',
          textAlign: TextAlign.center,
          style: context.texts.bodySmall?.copyWith(fontSize: 11.5, height: 1.4),
        ),
        const SizedBox(height: 6),
      ],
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
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            Expanded(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    Haptics.tap();
                    onPick();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: MoneeColors.indigo.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: hasPhoto
                              ? Image.file(
                                  File(photoPath!),
                                  width: 40,
                                  height: 40,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Icon(
                                    Icons.broken_image_rounded,
                                    size: 20,
                                    color: MoneeColors.indigo,
                                  ),
                                )
                              : const Icon(Icons.receipt_long_rounded, size: 20, color: MoneeColors.indigo),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Receipt',
                                style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                hasPhoto ? 'Receipt photo attached' : 'Add receipt photo',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.texts.titleSmall?.copyWith(
                                  color: hasPhoto ? context.colors.onSurface : context.colors.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          hasPhoto ? Icons.swap_horiz_rounded : Icons.chevron_right_rounded,
                          size: 20,
                          color: context.colors.onSurfaceVariant.withValues(alpha: 0.8),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (hasPhoto)
              IconButton(
                key: const Key('scan-pay-receipt-remove'),
                tooltip: 'Remove photo',
                onPressed: () {
                  Haptics.tap();
                  onRemove();
                },
                icon: Icon(Icons.close_rounded, size: 18, color: context.colors.onSurfaceVariant),
              ),
          ],
        ),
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
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Haptics.tap();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: context.texts.bodySmall?.copyWith(fontSize: 11.5),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.titleSmall?.copyWith(
                        color: selected ? context.colors.onSurface : context.colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: context.colors.onSurfaceVariant.withValues(alpha: 0.8),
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
