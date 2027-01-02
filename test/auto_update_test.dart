import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monee/data/app_state.dart';
import 'package:monee/data/models.dart';
import 'package:monee/data/update_service.dart';
import 'package:monee/theme/app_theme.dart';
import 'package:monee/widgets/update_sheet.dart';
import 'package:provider/provider.dart';

AppUpdate _update(String version, {String notes = ''}) => AppUpdate(
      version: version,
      tag: 'v$version',
      notes: notes,
      releaseUrl: 'https://github.com/Zerotracex-Stuff/monee/releases/tag/v$version',
      apkUrl: 'https://example.com/Monee-v$version.apk',
      apkName: 'Monee-v$version.apk',
      apkSize: 20 * 1024 * 1024,
      sha256: null,
      publishedAt: DateTime(2027, 1, 2),
    );

Future<void> _pumpHarness(WidgetTester tester, AppState state) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                key: const Key('run-auto-check'),
                onPressed: () => maybeAutoPromptForUpdate(context, state),
                child: const Text('check'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  tearDown(() => autoUpdateChecker = null);

  group('Update snooze settings', () {
    test('round trips the skipped version and timestamp', () {
      final settings = const AppSettings().copyWith(
        updateSkippedVersion: '1.10.6',
        updateSkippedAt: '2027-01-02T10:00:00.000Z',
      );
      expect(settings.updateSkippedVersion, '1.10.6');
      final restored = AppSettings.fromJson(settings.toJson());
      expect(restored.updateSkippedVersion, '1.10.6');
      expect(restored.updateSkippedAt, '2027-01-02T10:00:00.000Z');
      final cleared = settings.copyWith(updateSkippedVersion: null, updateSkippedAt: null);
      expect(cleared.updateSkippedVersion, isNull);
      expect(cleared.updateSkippedAt, isNull);
      // Untouched copyWith keeps the values.
      expect(settings.copyWith(name: 'Alex').updateSkippedVersion, '1.10.6');
    });

    test('older JSON without the fields still loads', () {
      final legacy = AppSettings.fromJson(const {'onboardingDone': true});
      expect(legacy.updateSkippedVersion, isNull);
      expect(legacy.updateSkippedAt, isNull);
    });

    test('snooze holds for 24 hours for the same version only', () {
      final now = DateTime.utc(2027, 1, 2, 12);
      final settings = const AppSettings().copyWith(
        updateSkippedVersion: '1.10.6',
        updateSkippedAt: now.subtract(const Duration(hours: 2)).toIso8601String(),
      );
      expect(isUpdateSnoozed(settings, '1.10.6', now: now), isTrue);
      expect(isUpdateSnoozed(settings, '1.10.7', now: now), isFalse);
      final expired = const AppSettings().copyWith(
        updateSkippedVersion: '1.10.6',
        updateSkippedAt: now.subtract(const Duration(hours: 24)).toIso8601String(),
      );
      expect(isUpdateSnoozed(expired, '1.10.6', now: now), isFalse);
      expect(isUpdateSnoozed(const AppSettings(), '1.10.6', now: now), isFalse);
    });
  });

  group('Automatic update prompt', () {
    testWidgets('shows What\'s new with Later, which snoozes that version', (tester) async {
      final state = AppState()
        ..unlocked = true
        ..settings = const AppSettings(onboardingDone: true);
      var calls = 0;
      autoUpdateChecker = () async {
        calls++;
        return _update(
          '99.0.0',
          notes: "## What's new\n- **Scan & Pay** is faster\n- Share Monee",
        );
      };
      await _pumpHarness(tester, state);

      await tester.tap(find.byKey(const Key('run-auto-check')));
      await tester.pumpAndSettle();

      expect(calls, 1);
      expect(find.text('Update available'), findsOneWidget);
      expect(find.text('Version 99.0.0 is ready'), findsOneWidget);
      expect(find.text('Download & install v99.0.0'), findsOneWidget);
      expect(find.byKey(const Key('update-later')), findsOneWidget);
      expect(find.textContaining('Scan & Pay is faster'), findsOneWidget);
      expect(find.textContaining('Share Monee'), findsOneWidget);
      expect(find.textContaining('keeps working either way'), findsOneWidget);

      // Later closes the sheet and remembers the skipped version.
      await tester.tap(find.byKey(const Key('update-later')));
      await tester.pumpAndSettle();
      expect(find.text('Update available'), findsNothing);
      expect(state.settings.updateSkippedVersion, '99.0.0');
      expect(state.settings.updateSkippedAt, isNotNull);

      // The same version stays quiet on the next check within 24 hours.
      await tester.tap(find.byKey(const Key('run-auto-check')));
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.text('Update available'), findsNothing);

      // A newer release prompts again even while the old one is snoozed.
      autoUpdateChecker = () async => _update('99.1.0', notes: 'Fresh notes');
      await tester.tap(find.byKey(const Key('run-auto-check')));
      await tester.pumpAndSettle();
      expect(find.text('Update available'), findsOneWidget);
      expect(find.text('Version 99.1.0 is ready'), findsOneWidget);
    });

    testWidgets('stays silent on errors and when already up to date', (tester) async {
      final state = AppState()..unlocked = true;
      await _pumpHarness(tester, state);

      autoUpdateChecker = () async => throw const UpdateException('No connection');
      await tester.tap(find.byKey(const Key('run-auto-check')));
      await tester.pumpAndSettle();
      expect(find.text('Update available'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(state.settings.updateSkippedVersion, isNull);

      autoUpdateChecker = () async => null;
      await tester.tap(find.byKey(const Key('run-auto-check')));
      await tester.pumpAndSettle();
      expect(find.text('Update available'), findsNothing);

      // A release no newer than the running build is ignored.
      autoUpdateChecker = () async => _update('0.0.1');
      await tester.tap(find.byKey(const Key('run-auto-check')));
      await tester.pumpAndSettle();
      expect(find.text('Update available'), findsNothing);
    });

    testWidgets('does not check in demo mode or while locked', (tester) async {
      var calls = 0;
      autoUpdateChecker = () async {
        calls++;
        return _update('99.0.0');
      };
      final state = AppState()
        ..unlocked = true
        ..settings = const AppSettings(onboardingDone: true, demoMode: true);
      await _pumpHarness(tester, state);
      await tester.tap(find.byKey(const Key('run-auto-check')));
      await tester.pumpAndSettle();
      expect(calls, 0);

      state.unlocked = false;
      state.settings = const AppSettings(onboardingDone: true);
      expect(await maybeAutoPromptForUpdate(tester.element(find.byKey(const Key('run-auto-check'))), state), isFalse);
      expect(calls, 0);
    });
  });
}
