import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monee/data/app_share.dart';
import 'package:monee/data/app_state.dart';
import 'package:monee/screens/more_tab.dart';
import 'package:monee/screens/settings_screen.dart';
import 'package:monee/theme/app_theme.dart';
import 'package:provider/provider.dart';

const String _expectedMessage = 'POV: You just paid someone through UPI.\n'
    '\n'
    "But this time, you didn't have to open your expense tracker. You didn't have to enter the amount. You didn't even have to remember to record it.\n"
    '\n'
    'Monee takes care of the expense entry when your UPI app opens. 👀\n'
    '\n'
    "And that's just the beginning.\n"
    '\n'
    'Budgets. Bills. Savings goals. Spending insights.\n'
    '\n'
    'All in one app. Completely offline. Your data never leaves your phone.\n'
    '\n'
    'No ads. No sign-up. No subscriptions.\n'
    '\n'
    'Sounds useful? Try Monee. 💚\n'
    '\n'
    '👉 https://zerotracex-stuff.github.io/monee/';

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: AppState(),
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  tearDown(() => shareMoneeHandler = null);

  test('share message leads with Scan & Pay and links the website', () {
    final message = moneeShareMessage();
    expect(message, _expectedMessage);
    expect(kMoneeWebsiteUrl, 'https://zerotracex-stuff.github.io/monee/');
    expect(message, startsWith('POV: You just paid someone through UPI.'));
    expect(message, contains('Monee takes care of the expense entry when your UPI app opens.'));
    expect(message, contains('Budgets. Bills. Savings goals. Spending insights.'));
    expect(message, contains('Completely offline.'));
    expect(message, endsWith('👉 $kMoneeWebsiteUrl'));
    expect(kMoneeShareSubject, contains('Monee'));
  });

  testWidgets('Settings → About shares the exact message', (tester) async {
    final shared = <({String text, String subject})>[];
    shareMoneeHandler = (text, subject) async {
      shared.add((text: text, subject: subject));
    };
    await _pump(tester, const SettingsScreen());

    final tile = find.byKey(const Key('setting-share-app'));
    await tester.scrollUntilVisible(
      tile,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    // The ambient background animates forever, so avoid pumpAndSettle here.
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Share Monee'), findsOneWidget);
    expect(find.text('Tell friends about Monee and its website'), findsOneWidget);

    await tester.tap(tile);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(shared, hasLength(1));
    expect(shared.single.text, _expectedMessage);
    expect(shared.single.subject, kMoneeShareSubject);
  });

  testWidgets('More → App shares the exact message', (tester) async {
    final shared = <({String text, String subject})>[];
    shareMoneeHandler = (text, subject) async {
      shared.add((text: text, subject: subject));
    };
    await _pump(tester, const MoreTab());

    final tile = find.byKey(const Key('more-share-app'));
    await tester.scrollUntilVisible(
      tile,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Share Monee'), findsOneWidget);

    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(shared, hasLength(1));
    expect(shared.single.text, _expectedMessage);
  });

  testWidgets('falls back to a copied message when sharing fails', (tester) async {
    shareMoneeHandler = (_, __) async => throw StateError('no share target');
    await _pump(tester, const SettingsScreen());

    final tile = find.byKey(const Key('setting-share-app'));
    await tester.scrollUntilVisible(
      tile,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(tile);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.textContaining("Couldn't open the share sheet"),
      findsOneWidget,
    );
  });
}
