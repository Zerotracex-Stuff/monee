/// UPI QR parsing and payment-link building.
///
/// Everything here is pure Dart so the rules can be unit tested without a
/// camera, network or native bridge. QR contents are treated as untrusted
/// input: only `upi://pay` links with a valid payee are accepted, and the
/// rebuilt link only ever targets that same scheme.
library;

/// A parsed UPI payment QR.
class UpiPaymentRequest {
  /// Decoded query parameters exactly as they appeared in the QR.
  final Map<String, String> parameters;

  /// Payee VPA (`pa`), e.g. `merchant@okaxis`.
  final String payeeAddress;

  /// Payee display name (`pn`), which may be empty.
  final String payeeName;

  /// Fixed amount (`am`) when the QR sets one, otherwise null for an open
  /// amount the person enters in Monee.
  final double? amount;

  /// UPI currency. Always `INR` for accepted requests.
  final String currency;

  /// Transaction note (`tn`) from the QR, which may be empty.
  final String note;

  /// Merchant transaction reference (`tr`), when present.
  final String? transactionReference;

  /// Merchant category code (`mc`), when present.
  final String? merchantCode;

  /// Original QR text, kept for diagnostics.
  final String raw;

  const UpiPaymentRequest({
    required this.parameters,
    required this.payeeAddress,
    required this.payeeName,
    required this.amount,
    required this.currency,
    required this.note,
    required this.transactionReference,
    required this.merchantCode,
    required this.raw,
  });

  /// True when the QR locks the amount and the person should not edit it.
  bool get hasFixedAmount => amount != null && amount! > 0;

  /// The best human name to show for the payee.
  String get displayPayeeName {
    final name = payeeName.trim();
    if (name.isNotEmpty) return name;
    final fromAddress = _handleOf(payeeAddress);
    if (fromAddress.isNotEmpty) return fromAddress;
    return 'UPI payee';
  }

  /// A privacy-friendly version of the payee VPA for the payment sheet.
  String get maskedPayeeAddress => maskUpiId(payeeAddress);

  /// Default transaction title: payee name first, then the QR note, then the
  /// VPA handle.
  String get suggestedTitle {
    final name = payeeName.trim();
    if (name.isNotEmpty) return name;
    final qrNote = note.trim();
    if (qrNote.isNotEmpty) return qrNote;
    final fromAddress = _handleOf(payeeAddress);
    return fromAddress.isNotEmpty ? fromAddress : displayPayeeName;
  }
}

String _handleOf(String vpa) {
  final at = vpa.indexOf('@');
  if (at <= 0) return vpa.trim();
  return vpa.substring(0, at).trim();
}

/// Masks the local part of a UPI ID while keeping it recognisable, e.g.
/// `merchant@okaxis` becomes `me•••@okaxis`.
String maskUpiId(String vpa) {
  final trimmed = vpa.trim();
  final at = trimmed.indexOf('@');
  if (at <= 0) return '••••';
  final user = trimmed.substring(0, at);
  final domain = trimmed.substring(at);
  final visible = user.length <= 2 ? user.substring(0, 1) : user.substring(0, 2);
  return '$visible•••$domain';
}

String? _param(Map<String, String> params, String key) {
  final target = key.toLowerCase();
  for (final entry in params.entries) {
    if (entry.key.toLowerCase() == target) return entry.value;
  }
  return null;
}

final RegExp _amountPattern = RegExp(r'^\d+(\.\d{1,2})?$');

/// Parses raw QR text into a UPI payment request.
///
/// Returns null for anything that is not a valid `upi://pay` link with a
/// payee, a supported INR currency and, when present, a positive amount with
/// at most two decimals.
UpiPaymentRequest? parseUpiQr(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return null;
  if (uri.scheme.toLowerCase() != 'upi') return null;
  if (uri.host.toLowerCase() != 'pay') return null;

  final params = <String, String>{};
  for (final entry in uri.queryParameters.entries) {
    params[entry.key] = entry.value;
  }

  final pa = (_param(params, 'pa') ?? '').trim();
  if (pa.isEmpty || pa.contains(RegExp(r'\s')) || !pa.contains('@')) return null;

  final currencyRaw = (_param(params, 'cu') ?? '').trim();
  final currency = currencyRaw.isEmpty ? 'INR' : currencyRaw.toUpperCase();
  if (currency != 'INR') return null;

  double? amount;
  final amountRaw = (_param(params, 'am') ?? '').trim();
  if (amountRaw.isNotEmpty) {
    if (!_amountPattern.hasMatch(amountRaw)) return null;
    final parsed = double.tryParse(amountRaw);
    if (parsed == null || !parsed.isFinite || parsed <= 0) return null;
    amount = parsed;
  }

  final pn = (_param(params, 'pn') ?? '').trim();
  final tn = (_param(params, 'tn') ?? '').trim();
  final tr = (_param(params, 'tr') ?? '').trim();
  final mc = (_param(params, 'mc') ?? '').trim();

  return UpiPaymentRequest(
    parameters: Map.unmodifiable(params),
    payeeAddress: pa,
    payeeName: pn,
    amount: amount,
    currency: 'INR',
    note: tn,
    transactionReference: tr.isEmpty ? null : tr,
    merchantCode: mc.isEmpty ? null : mc,
    raw: trimmed,
  );
}

/// Formats an INR amount for UPI links: plain digits with two decimals.
String formatUpiAmount(double amount) => amount.toStringAsFixed(2);

/// Builds a clean `upi://pay` link from a parsed QR, preserving merchant
/// fields such as `tr`, `mc`, `mode` and `purpose` while overriding the
/// amount, title and currency.
///
/// [note] is used as the transaction note (`tn`) when non-empty.
String buildUpiPayUri(
  UpiPaymentRequest request, {
  required double amount,
  String? note,
}) {
  if (!amount.isFinite || amount <= 0) {
    throw ArgumentError.value(amount, 'amount', 'UPI amount must be positive');
  }
  final overrideKeys = {'pa', 'pn', 'am', 'cu', 'tn'};
  final params = <String, String>{};
  params['pa'] = request.payeeAddress;
  final pn = request.payeeName.trim();
  if (pn.isNotEmpty) params['pn'] = pn;
  params['am'] = formatUpiAmount(amount);
  params['cu'] = 'INR';
  final tn = (note ?? request.note).trim();
  if (tn.isNotEmpty) params['tn'] = tn;

  for (final entry in request.parameters.entries) {
    final key = entry.key.toLowerCase();
    if (overrideKeys.contains(key)) continue;
    params[entry.key] = entry.value;
  }

  final query = params.entries
      .map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
      .join('&');
  return 'upi://pay?$query';
}

/// Formats an INR amount for display in the payment UI, e.g. `₹450.00`.
String formatInr(double amount) => '₹${amount.toStringAsFixed(2)}';

/// Stable lookup key for per-payee memory (remembered titles and categories).
String upiMemoryKey(String? payeeAddress) => (payeeAddress ?? '').trim().toLowerCase();

/// A payment that was handed to a UPI app but not yet confirmed as paid or
/// not paid. Persisted so Monee can ask again after being closed.
class PendingUpiPayment {
  final String rawQr;
  final double amount;
  final String title;
  final String accountId;
  final String categoryId;
  final DateTime createdAt;

  const PendingUpiPayment({
    required this.rawQr,
    required this.amount,
    required this.title,
    required this.accountId,
    required this.categoryId,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'rawQr': rawQr,
        'amount': amount,
        'title': title,
        'accountId': accountId,
        'categoryId': categoryId,
        'createdAt': createdAt.toIso8601String(),
      };

  static PendingUpiPayment? fromJson(dynamic value) {
    if (value is! Map) return null;
    final rawQr = value['rawQr']?.toString().trim() ?? '';
    final title = value['title']?.toString().trim() ?? '';
    final accountId = value['accountId']?.toString().trim() ?? '';
    final categoryId = value['categoryId']?.toString().trim() ?? '';
    final amountRaw = value['amount'];
    final amount = amountRaw is num ? amountRaw.toDouble() : double.tryParse('${amountRaw ?? ''}');
    final createdAtRaw = value['createdAt']?.toString();
    final createdAt = createdAtRaw == null ? null : DateTime.tryParse(createdAtRaw);
    if (rawQr.isEmpty ||
        title.isEmpty ||
        accountId.isEmpty ||
        categoryId.isEmpty ||
        amount == null ||
        !amount.isFinite ||
        amount <= 0 ||
        createdAt == null) {
      return null;
    }
    return PendingUpiPayment(
      rawQr: rawQr,
      amount: amount,
      title: title,
      accountId: accountId,
      categoryId: categoryId,
      createdAt: createdAt,
    );
  }
}
