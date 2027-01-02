import 'package:flutter_test/flutter_test.dart';
import 'package:monee/data/app_state.dart';
import 'package:monee/data/models.dart';

void main() {
  group('Full balance formatting', () {
    test('compactMoney now shows the complete grouped amount with decimals', () {
      final state = AppState()..settings = const AppSettings(baseCurrency: 'INR');
      final full = state.compactMoney(125000.5, currency: 'INR');
      expect(full, state.money(125000.5, currency: 'INR'));
      expect(full, contains('125,000.50'));
      expect(full, contains('₹'));
      expect(full, isNot(matches(RegExp(r'[KLM]'))));
      expect(full, isNot(contains('Cr')));
    });

    test('large balances are never abbreviated', () {
      final state = AppState()..settings = const AppSettings(baseCurrency: 'INR');
      for (final amount in [1500.0, 125000.0, 12500000.25]) {
        final text = state.compactMoney(amount);
        expect(text, state.money(amount));
        expect(text, contains('.'));
        expect(text, isNot(matches(RegExp(r'\d[KLM]\b'))));
      }
    });

    test('keeps negatives, zero-decimal currencies and Hide amounts', () {
      final state = AppState()..settings = const AppSettings(baseCurrency: 'INR');
      expect(state.compactMoney(-4500.75, currency: 'INR'), contains('4,500.75'));
      expect(state.compactMoney(-4500.75, currency: 'INR'), startsWith('-'));

      final yen = state.compactMoney(125000, currency: 'JPY');
      expect(yen, state.money(125000, currency: 'JPY'));
      expect(yen, isNot(contains('.')));

      final hidden = AppState()
        ..settings = const AppSettings(baseCurrency: 'INR', hideAmounts: true);
      expect(hidden.compactMoney(125000.5), '••••');
    });
  });
}
