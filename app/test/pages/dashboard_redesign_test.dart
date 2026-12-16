import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/main.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/state/period_state.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

void main() {
  late Directory dir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final root = Platform.environment['FLUTTER_ROOT'];
    for (final font in {
      'Roboto': ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf'],
      'MaterialIcons': ['MaterialIcons-Regular.otf'],
    }.entries) {
      final loader = FontLoader(font.key);
      for (final name in font.value) {
        final file = File('$root/bin/cache/artifacts/material_fonts/$name');
        if (file.existsSync()) {
          loader.addFont(file.readAsBytes().then((b) => ByteData.sublistView(b)));
        }
      }
      await loader.load();
    }
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    useMemoryKeyStore();
    dir = Directory.systemTemp.createTempSync('kalix_dashboard_');
    SharedPreferences.setMockInitialValues({});
    AppScope.resetForTest();
    await AppScope.init();
    DatabaseService.testDatabasePath = p.join(dir.path, 'test.db');
    await DatabaseService.resetAndDeleteTestDatabase();
    Future<void> add(String id, int cents, TransactionType type) =>
        DatabaseService.instance.insertTransaction(
          Transaction(
            id: id,
            amountCents: cents,
            category: 'Autres',
            description: id,
            date: DateTime.now(),
            type: type,
          ),
          userId: AppScope.activeUserId,
        );
    await add('Salaire', 185000, TransactionType.income);
    await add('Courses', 42350, TransactionType.expense);
  });

  tearDownAll(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = null;
    dir.deleteSync(recursive: true);
  });

  testWidgets('l’accueil montre le solde, le reste par jour et les raccourcis',
      (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final opened = <int>[];
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: const Color(0xFF0B0B0D)),
      home: Scaffold(
        body: DashboardPage(period: PeriodState(), onNavigate: opened.add),
      ),
    ));
    for (var i = 0; i < 60; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (Platform.environment['KALIX_SHOT'] != null) {
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile(Platform.environment['KALIX_SHOT']!));
    }
    expect(find.textContaining('par jour jusqu’à la fin du mois'), findsOneWidget);
    for (final label in ['Opérations', 'Comptes']) {
      await tester.tap(find.text(label).first);
    }
    expect(opened, [2, 23]);
  });
}
