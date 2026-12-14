import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/pages/recurring_page.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/recurring_rule_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/memory_key_store.dart';

/// Catalogue KALIX-F05551–05600 : l'éditeur de récurrence ne proposait
/// aucun choix de compte (champ absent), alors que le moteur de génération
/// savait déjà affecter correctement `accountId`. Corrigé le 2026-12-14 :
/// vérifie qu'une récurrence créée pour un second compte génère bien ses
/// transactions sur ce compte, pas sur « default ».
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = Directory.systemTemp.createTempSync('kalix_recur_acc_');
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
      'une récurrence créée pour un second compte génère ses transactions dessus',
      (tester) async {
    // Un seul vrai compte existe (donc présélectionné dans le menu
    // déroulant « Compte », sans qu'il soit nécessaire de le manipuler) :
    // s'il n'était pas transmis par l'éditeur, la génération créerait la
    // transaction sur l'identifiant littéral « default », qui ne
    // correspond à aucun compte réel ici.
    late Account onlyAccount;
    await tester.runAsync(() async {
      onlyAccount = await AccountService.create(
        name: 'Livret A',
        type: AccountType.savings,
        initialBalanceCents: 0,
      );
      await tester.pumpWidget(const MaterialApp(home: RecurringPage()));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 200));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Ajouter'));
    await tester.pump();

    await tester.enterText(find.widgetWithText(TextField, 'Nom'), 'Virement épargne');
    await tester.enterText(
        find.widgetWithText(TextField, 'Montant (€)'), '100');

    expect(find.text('Livret A'), findsWidgets);

    await tester.runAsync(() async {
      await tester.tap(find.text('Créer'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });

    late int generated;
    await tester.runAsync(() async {
      generated = await RecurringRuleService.instance
          .generateDue(userId: AppScope.activeUserId);
    });
    expect(generated, 1);

    late List onlyAccountTxs;
    await tester.runAsync(() async {
      onlyAccountTxs = await AccountService.transactionsFor(onlyAccount.id);
    });
    expect(onlyAccountTxs, hasLength(1));
    expect(onlyAccountTxs.first.description, 'Virement épargne');
  });
}
