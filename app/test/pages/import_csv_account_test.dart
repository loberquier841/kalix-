import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/pages/import_csv_page.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

/// Avant ce correctif, l'étape de catégorisation automatique de
/// `ImportCsvPage._executeImport` reconstruisait chaque `PreparedTransaction`
/// sans copier `accountId` (ni `transferAccountId`/`isReconciled`) : un import
/// CSV ciblant explicitement un second compte (colonne « account ») se
/// retrouvait silencieusement réaffecté au compte « default ». Corrigé le
/// 2026-12-14.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = Directory.systemTemp.createTempSync('kalix_import_acc_');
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
      'un import CSV avec colonne account cible le bon compte, pas « default »',
      (tester) async {
    late Account second;
    await tester.runAsync(() async {
      second = await AccountService.create(
        name: 'Livret A',
        type: AccountType.savings,
        initialBalanceCents: 0,
      );
      await tester.pumpWidget(const MaterialApp(home: ImportCsvPage()));
      await tester.pump();
    });
    await tester.pump();

    await tester.enterText(
      find.byType(TextField).first,
      'date;label;amount;account\n'
      '15/01/2026;Virement épargne;-5000;${second.id}',
    );

    await tester.runAsync(() async {
      await tester.tap(find.text('Analyser'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    await tester.runAsync(() async {
      await tester.tap(find.text('Valider l\'importation'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 200));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 200));

    // Confirme la boîte de dialogue « Confirmer l'importation ».
    await tester.runAsync(() async {
      await tester.tap(find.text('Importer'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    late List<Transaction> onSecondAccount;
    late List<Transaction> onDefaultAccount;
    await tester.runAsync(() async {
      onSecondAccount = await AccountService.transactionsFor(second.id);
      onDefaultAccount = await AccountService.transactionsFor('default');
    });
    expect(onSecondAccount, hasLength(1));
    expect(onSecondAccount.first.description, 'Virement épargne');
    expect(onDefaultAccount, isEmpty);
  });
}
