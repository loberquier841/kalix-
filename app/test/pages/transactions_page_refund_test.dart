import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/models/category.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/pages/transactions_page.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

/// Le modèle `TransactionType.refund` existait déjà (catalogue
/// KALIX-F05751–05800), mais l'éditeur ne proposait que
/// Dépense/Revenu/Transfert : impossible de créer un remboursement depuis
/// l'interface. Corrigé le 2026-12-13.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = Directory.systemTemp.createTempSync('kalix_tx_refund_');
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
      'créer une transaction via "Remboursement" l’enregistre avec le bon type',
      (tester) async {
    // Écran assez haut pour que le menu construise toutes les catégories :
    // ses éléments hors champ n'existent pas dans l'arbre.
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await AccountService.create(
        name: 'Compte courant',
        type: AccountType.checking,
        initialBalanceCents: 0,
      );
      await tester.pumpWidget(const MaterialApp(home: TransactionsPage()));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    await tester.runAsync(() async {
      await tester.tap(find.text('Ajouter'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 200));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Remboursement'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Remboursement'));
      await tester.pump();
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Montant'), '42.50');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Description'),
          'Remboursement assurance');
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    // La catégorie est obligatoire ; ses choix arrivent d'une lecture
    // asynchrone de la base, de durée variable selon la charge.
    final categoryField = find.byType(DropdownButtonFormField<Category>);
    bool categoriesLoaded() =>
        tester
            .widget<DropdownButton<Category>>(
                find.byType(DropdownButton<Category>))
            .items
            ?.any((item) => item.value?.name == 'Alimentation') ==
        true;
    for (var i = 0; i < 100 && !categoriesLoaded(); i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    await tester.ensureVisible(categoryField);
    await tester.pumpAndSettle();
    await tester.tap(categoryField);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alimentation').last);
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      await tester.tap(find.text('Ajouter').last);
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    late List<Transaction> all;
    await tester.runAsync(() async {
      all = await DatabaseService.instance
          .getTransactions(userId: AppScope.activeUserId);
    });
    expect(all, hasLength(1));
    expect(all.first.type, TransactionType.refund);
    expect(all.first.description, 'Remboursement assurance');
  });
}
