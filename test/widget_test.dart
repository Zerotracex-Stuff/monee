import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monee/data/app_state.dart';
import 'package:monee/screens/onboarding_screen.dart';
import 'package:monee/theme/app_theme.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('onboarding renders and advances through pages', (tester) async {
    final state = AppState();
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const OnboardingScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Monee'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Plan a month,\nwatch it live'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('Explore with demo data'), findsOneWidget);

    await tester.tap(find.text('Get started'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Set up your ledger'), findsOneWidget);
    expect(find.text('Your name'), findsOneWidget);
    expect(find.text('Start using Monee'), findsOneWidget);
  });
}
