import 'app_state.dart';
import 'models.dart';

/// Result of heuristically reading a bank alert or payment message.
class ParsedBankMessage {
  final double? amount;
  final String title;
  final bool isIncome;
  final String? templateId;
  final String? templateName;
  final String? categoryId;
  final String status;

  const ParsedBankMessage({
    required this.amount,
    required this.title,
    required this.isIncome,
    this.templateId,
    this.templateName,
    this.categoryId,
    required this.status,
  });
}

double? _extractAmount(String message) {
  final cleaned = message.replaceAll(',', '.');
  final patterns = [
    RegExp(r'(?:rs\.?|inr|₹|\$|€|£|usd|eur|gbp|aed|sar|pkr|bdt|ngn|kes|php|idr|myr|thb|vnd|zar|egp)\s*([0-9]+(?:\.[0-9]{1,2})?)', caseSensitive: false),
    RegExp(r'([0-9]+(?:\.[0-9]{1,2})?)\s*(?:rs\.?|inr|usd|eur|gbp|aed|sar|pkr|bdt|ngn|kes|php|idr|myr|thb|vnd|zar|egp|₹|\$|€|£)', caseSensitive: false),
    RegExp(r'(?:amount|amt|debited|credited|spent|paid|received|dr|cr)[^0-9]{0,14}([0-9]+(?:\.[0-9]{1,2})?)', caseSensitive: false),
    RegExp(r'([0-9]+\.[0-9]{2})'),
  ];
  for (final p in patterns) {
    final m = p.firstMatch(message);
    if (m != null) {
      final value = double.tryParse(m.group(1)!);
      if (value != null && value > 0) return value;
    }
  }
  return null;
}

String? _extractBetween(String text, String before, String after) {
  var start = 0;
  if (before.isNotEmpty) {
    final i = text.toLowerCase().indexOf(before.toLowerCase());
    if (i < 0) return null;
    start = i + before.length;
  }
  var end = text.length;
  if (after.isNotEmpty) {
    final j = text.toLowerCase().indexOf(after.toLowerCase(), start);
    if (j >= 0) end = j;
  }
  if (end <= start) return null;
  return text.substring(start, end).trim();
}

String _fallbackTitle(String message) {
  var line = message.split(RegExp(r'[\r\n]')).first.trim();
  line = line.replaceAll(RegExp(r'(rs\.?|inr|usd|eur|gbp|aed|sar|₹|\$|€|£)\s*[0-9]+(?:\.[0-9]{1,2})?', caseSensitive: false), '').trim();
  line = line.replaceAll(RegExp(r'\s+'), ' ');
  if (line.length > 60) line = '${line.substring(0, 57)}…';
  return line.isEmpty ? 'Parsed transaction' : line;
}

/// Reads [message] using the user's scanner templates first, then falls back to
/// currency/amount heuristics and an income/expense guess.
ParsedBankMessage parseBankMessage(AppState state, String message) {
  final text = message.trim();
  if (text.isEmpty) {
    return const ParsedBankMessage(amount: null, title: '', isIncome: false, status: '');
  }
  ScannerTemplate? matched;
  for (final t in state.scannerTemplates) {
    if (t.contains.trim().isNotEmpty && text.toLowerCase().contains(t.contains.trim().toLowerCase())) {
      matched = t;
      break;
    }
  }
  double? amount;
  String title = '';
  if (matched != null) {
    final rawAmount = _extractBetween(text, matched.amountBefore, matched.amountAfter);
    if (rawAmount != null) {
      final cleaned = rawAmount.replaceAll(RegExp(r'[^0-9.,]'), '').replaceAll(',', '.');
      amount = double.tryParse(cleaned);
    }
    title = _extractBetween(text, matched.titleBefore, matched.titleAfter) ?? '';
  }
  amount ??= _extractAmount(text);
  if (title.trim().isEmpty) title = _fallbackTitle(text);
  final lower = text.toLowerCase();
  final income = lower.contains('credited') || lower.contains('received') || lower.contains('deposited') || lower.contains('refund');
  return ParsedBankMessage(
    amount: amount,
    title: title.trim(),
    isIncome: income,
    templateId: matched?.id,
    templateName: matched?.name,
    categoryId: matched?.categoryId,
    status: matched != null
        ? 'Matched template “${matched.name}”'
        : (amount != null ? 'Parsed with smart heuristics' : 'Could not find an amount — enter it manually'),
  );
}
