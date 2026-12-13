import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/pages/accounts_page.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/memory_key_store.dart';

/// Le catalogue (KALIX-F05401–05450) notait le solde initial comme
/// « non modifiable depuis un écran accessible » : vérifie que ce n'est
/// plus le cas depuis l'ouverture de AccountsPage (2026-12-12).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir =
        Directory.systemTemp.createTempSync('kalix_initial_balance_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );
    DatabaseService.testDatabasePath = p.join(tempDir.path, 'test.db');
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppScope.resetForTest();
    await AppScope.init();
    await DatabaseService.resetAndDeleteTestDatabase();
  });

  testWidgets(
      'modifier un compte permet de changer son solde initial existant',
      (tester) async {
    late Account account;
    await tester.runAsync(() async {
      account = await AccountService.create(
        name: 'Livret',
        type: AccountType.savings,
        initialBalanceCents: 10000,
      );
      await tester.pumpWidget(const MaterialApp(home: AccountsPage()));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    await tester.runAsync(() async {
      await tester.tap(find.text('Livret'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Solde initial (centimes)'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Solde initial (centimes)'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    await tester.runAsync(() async {
      await tester.enterText(find.byType(TextField).last, '25000');
      await tester.pump();
      await tester.tap(find.text('OK'));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 200));

    await tester.runAsync(() async {
      await tester.tap(find.text('Enregistrer'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    late Account? updated;
    await tester.runAsync(() async {
      updated = await AccountService.getAccount(account.id);
    });
    expect(updated, isNotNull);
    expect(updated!.initialBalanceCents, 25000);
  });
}
