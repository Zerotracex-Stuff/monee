// Captures real Monee screens as PNGs for the landing page.
//
// This file lives outside `test/` on purpose: the regular CI test job only runs
// `test/`, while the Pages workflow runs this file explicitly after booting the
// real AppState against an on-disk SQLite database and loading the app's own
// demo ledger. Every screenshot is a render of the actual widgets with the
// bundled Manrope, Sora and Material Icons fonts.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monee/data/app_state.dart';
import 'package:monee/screens/accounts_screen.dart';
import 'package:monee/screens/automation_screen.dart';
import 'package:monee/screens/budget_detail.dart';
import 'package:monee/screens/categories_screen.dart';
import 'package:monee/screens/data_screen.dart';
import 'package:monee/screens/goals_screen.dart';
import 'package:monee/screens/home_customize_screen.dart';
import 'package:monee/screens/lock_screen.dart';
import 'package:monee/screens/onboarding_screen.dart';
import 'package:monee/screens/scan_pay_flow.dart';
import 'package:monee/screens/settings_screen.dart';
import 'package:monee/screens/tools_screen.dart';
import 'package:monee/screens/transaction_detail.dart';
import 'package:monee/screens/transaction_editor.dart';
import 'package:monee/theme/app_theme.dart';
import 'package:monee/data/upi.dart';
import 'package:monee/widgets/monee_shell.dart';
import 'package:monee/widgets/recede_route.dart';
import 'package:monee/widgets/safe_to_spend_card.dart';
import 'package:monee/widgets/ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _outDir = 'site/screenshots';

final GlobalKey _shotKey = GlobalKey();
late AppState _state;
late Directory _tempDir;

/// Keeps path_provider inside the temp directory even when the host build
/// registers a real desktop implementation.
class _FakePathProvider extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  final String root;

  _FakePathProvider(this.root);

  @override
  Future<String?> getTemporaryPath() async => '$root/tmp';

  @override
  Future<String?> getApplicationDocumentsPath() async => '$root/docs';

  @override
  Future<String?> getApplicationSupportPath() async => '$root/support';

  @override
  Future<String?> getApplicationCachePath() async => '$root/cache';
}

Future<void> _loadFont(String family, File file) async {
  final bytes = file.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(Uint8List.fromList(bytes))));
  await loader.load();
}

File? _findMaterialIcons() {
  final candidates = <File>[];
  final env = Platform.environment['FLUTTER_ROOT'];
  if (env != null && env.isNotEmpty) {
    candidates.add(File('$env/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'));
  }
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 12; i++) {
    candidates
      ..add(File('${dir.path}/material_fonts/MaterialIcons-Regular.otf'))
      ..add(File('${dir.path}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))
      ..add(File('${dir.path}/artifacts/material_fonts/MaterialIcons-Regular.otf'));
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  for (final file in candidates) {
    if (file.existsSync()) return file;
  }
  return null;
}

Future<void> _loadFonts() async {
  await _loadFont('Manrope', File('assets/fonts/Manrope.ttf'));
  await _loadFont('Sora', File('assets/fonts/Sora.ttf'));
  final icons = _findMaterialIcons();
  if (icons != null) {
    await _loadFont('MaterialIcons', icons);
  } else {
    // ignore: avoid_print
    print('WARNING: MaterialIcons-Regular.otf not found; icons may render as boxes.');
  }
}

Widget _app(
  AppState state,
  Widget home, {
  ThemeMode mode = ThemeMode.light,
}) {
  return ChangeNotifierProvider<AppState>.value(
    value: state,
    child: RepaintBoundary(
      key: _shotKey,
      child: MaterialApp(
        // A fresh key gives every capture its own Navigator so sheets never
        // leak from one screenshot into the next.
        key: UniqueKey(),
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: home,
      ),
    ),
  );
}

Widget _shell(
  AppState state,
  void Function(BuildContext context) onContext, {
  int index = 0,
  ThemeMode mode = ThemeMode.light,
}) {
  return _app(
    state,
    Builder(
      builder: (context) {
        onContext(context);
        return MoneeShell(initialIndex: index, autoCheckUpdates: false);
      },
    ),
    mode: mode,
  );
}

Future<void> _frames(WidgetTester tester, [int count = 10, int ms = 60]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  // Let file-backed images (receipt photos) finish decoding before capture.
  await tester.pump(const Duration(milliseconds: 80));
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 260)));
  await tester.pump(const Duration(milliseconds: 80));
  final boundary = _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$_outDir/$name.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(data!.buffer.asUint8List());
    image.dispose();
  });
  // ignore: avoid_print
  print('captured $_outDir/$name.png');
}

Future<void> _pumpDirect(WidgetTester tester, Widget screen,
    {ThemeMode mode = ThemeMode.light}) async {
  await tester.pumpWidget(_app(_state, screen, mode: mode));
  await _frames(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    _tempDir = Directory.systemTemp.createTempSync('monee_screens_');
    Directory('${_tempDir.path}/docs').createSync(recursive: true);
    Directory('${_tempDir.path}/tmp').createSync(recursive: true);
    PathProviderPlatform.instance = _FakePathProvider(_tempDir.path);
    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      pathChannel,
      (call) async => _tempDir.path,
    );
    await _loadFonts();
    // Always start from a clean ledger so stale local runs cannot leak in.
    final dbPath = p.join(await databaseFactory.getDatabasesPath(), 'monee.db');
    await databaseFactory.deleteDatabase(dbPath);
  });

  testWidgets('capture landing page screenshots', (tester) async {
    debugDisableShadows = false;
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    tester.view.padding = const FakeViewPadding(top: 88);
    tester.view.viewPadding = const FakeViewPadding(top: 88);
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      _state = AppState();
      await _state.init();
      await _state.loadDemoData();
      await _state.updateSettings(
        _state.settings.copyWith(name: 'Maya', demoMode: false),
      );
    });

    BuildContext? homeCtx;

    // Onboarding welcome + setup.
    await _pumpDirect(tester, const OnboardingScreen());
    await _shot(tester, 'onboarding');
    await tester.tap(find.text('Continue'));
    await _frames(tester, 9);
    await tester.tap(find.text('Continue'));
    await _frames(tester, 9);
    await _shot(tester, 'onboarding_finish');
    await tester.tap(find.text('Get started'));
    await _frames(tester, 8);
    await _shot(tester, 'onboarding_setup');

    // Main tabs through the real shell.
    for (final entry in const [
      (0, 'home'),
      (1, 'activity'),
      (2, 'budgets'),
      (3, 'insights'),
      (4, 'more'),
    ]) {
      homeCtx = null;
      await tester.pumpWidget(_shell(_state, (c) => homeCtx = c, index: entry.$1));
      await _frames(tester, 12);
      await _shot(tester, entry.$2);
      if (entry.$1 == 0) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -640));
        await _frames(tester, 12);
        await _shot(tester, 'home_sections');
      }
    }

    // Home in the dark theme.
    await tester.pumpWidget(
      _shell(_state, (c) => homeCtx = c, index: 0, mode: ThemeMode.dark),
    );
    await _frames(tester, 12);
    await _shot(tester, 'home_dark');

    // Lock screen.
    await _pumpDirect(tester, const LockScreen());
    await _shot(tester, 'lock');

    // Full pages opened from More / Home.
    await _pumpDirect(tester, const GoalsScreen());
    await _shot(tester, 'goals');
    await _pumpDirect(tester, const GoalDetailScreen(goalId: 'goal_japan'));
    await _shot(tester, 'goal_detail');
    await _pumpDirect(tester, const BudgetDetailScreen(budgetId: 'budget_essentials'));
    await _shot(tester, 'budget_detail');
    await _pumpDirect(tester, const ToolsScreen());
    await _shot(tester, 'tools');
    await _pumpDirect(tester, const AutomationScreen());
    await _shot(tester, 'automation');
    await _pumpDirect(tester, const DataScreen());
    await _shot(tester, 'data');
    await _pumpDirect(tester, const SettingsScreen());
    await _shot(tester, 'settings');
    await _pumpDirect(tester, const HomeCustomizeScreen());
    await _shot(tester, 'home_customize');
    await _pumpDirect(tester, const CategoriesScreen());
    await _shot(tester, 'categories');

    // Accounts opens as a floating stacked sheet from Home.
    homeCtx = null;
    await tester.pumpWidget(_shell(_state, (c) => homeCtx = c));
    await _frames(tester, 12);
    Navigator.of(homeCtx!).push(
      RecedePageRoute<void>(stack: true, builder: (_) => const AccountsScreen()),
    );
    await _frames(tester, 14);
    await _shot(tester, 'accounts');

    // Transaction editor as a floating sheet, pre-filled from a shared alert.
    homeCtx = null;
    await tester.pumpWidget(_shell(_state, (c) => homeCtx = c));
    await _frames(tester, 12);
    Navigator.of(homeCtx!).push(
      RecedePageRoute<void>(
        stack: true,
        builder: (_) => const TransactionEditorScreen(
          prefillTitle: 'Blue Bottle Coffee',
          prefillAmount: 6.75,
          prefillCategoryId: 'cat_coffee',
          prefillNote: 'Flat white & croissant',
        ),
      ),
    );
    await _frames(tester, 14);
    await _shot(tester, 'editor');

    // Transaction detail sheet for the receipt entry.
    final receipt = _state.transactions.firstWhere(
      (t) => t.photoPath != null && t.photoPath!.endsWith('demo_receipt.png'),
    );
    homeCtx = null;
    await tester.pumpWidget(_shell(_state, (c) => homeCtx = c));
    await _frames(tester, 12);
    // Decode the file-backed receipt photo inside the real async zone so the
    // destination hero has pixels ready before the route opens.
    final receiptFile = File(receipt.photoPath!);
    // ignore: avoid_print
    print('receipt photo exists: ${receiptFile.existsSync()} (${receiptFile.path})');
    await tester.runAsync(() async {
      await precacheImage(FileImage(receiptFile), homeCtx!);
    });
    await _frames(tester, 4);
    Navigator.of(homeCtx!).push(
      RecedePageRoute<void>(
        stack: true,
        builder: (_) => TransactionDetailScreen(txId: receipt.id),
      ),
    );
    await _frames(tester, 14);
    await _shot(tester, 'transaction_detail');

    // Cash flow sheet from the safe-to-spend card.
    homeCtx = null;
    await tester.pumpWidget(_shell(_state, (c) => homeCtx = c));
    await _frames(tester, 12);
    showCashFlowSheet(homeCtx!);
    await _frames(tester, 14);
    await _shot(tester, 'cash_flow');

    // Scan & pay review sheet for a fixed-amount UPI QR.
    homeCtx = null;
    await tester.pumpWidget(_shell(_state, (c) => homeCtx = c));
    await _frames(tester, 12);
    final upiRequest = parseUpiQr(
      'upi://pay?pa=chaiwala@okaxis&pn=Chai%20Wala&am=450.00&cu=INR&tr=TR12345&mc=5814',
    )!;
    showGlassSheet<void>(
      homeCtx!,
      (_) => ScanPaySheet(
        request: upiRequest,
        payHandler: (_) async => false,
      ),
      scrollable: false,
    );
    await _frames(tester, 14);
    await _shot(tester, 'scan_pay');

    // Let lingering controllers and timers dispose cleanly.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));
    debugDisableShadows = true;
  });
}
