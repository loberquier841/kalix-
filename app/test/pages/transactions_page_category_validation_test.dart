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

/// Le dialogue complet « Nouvelle transaction / Modifier la transaction »
/// (`_TransactionDialog`, seul chemin pour modifier une transaction
/// existante) ignorait entièrement les règles de validation d'une catégorie
/// (montant maximum, note obligatoire...) : elles n'étaient appliquées que
/// dans la feuille de saisie rapide. Corrigé le 2026-12-15.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir =
        Directory.systemTemp.createTempSync('kalix_tx_category_validation_');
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
      'le dialogue complet refuse un montant au-dessus du plafond de la catégorie',
      (tester) async {
    final now = DateTime.now();

    await tester.runAsync(() async {
      await AccountService.create(
        name: 'Compte courant',
        type: AccountType.checking,
        initialBalanceCents: 0,
      );
      await DatabaseService.instance.insertCategory(
        Category(
          id: 'cat_plafonnee',
          name: 'Loisirs plafonnés',
          validationRules: const CategoryValidationRules(maxAmountCents: 5000),
          userId: AppScope.activeUserId,
          createdAt: now,
          updatedAt: now,
        ),
        userId: AppScope.activeUserId,
      );

      await tester.pumpWidget(const MaterialApp(home: TransactionsPage()));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    await tester.runAsync(() async {
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 200));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 200));

    await tester.runAsync(() async {
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Montant'),
        '100',
      );
      await tester.pump();
    });
    await tester.pump();

    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(DropdownButtonFormField<Category>, 'Catégorie'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 200));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 200));

    await tester.runAsync(() async {
      await tester.tap(find.text('Loisirs plafonnés').last);
      await tester.pump();
    });
    await tester.pump();

    await tester.runAsync(() async {
      await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Ajouter'),
      ));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    // Le dialogue reste ouvert : l'enregistrement a été refusé.
    expect(find.text('Nouvelle transaction'), findsOneWidget);
    expect(find.textContaining('Montant maximum'), findsOneWidget);

    late List<Transaction> all;
    await tester.runAsync(() async {
      all = await DatabaseService.instance
          .getTransactions(userId: AppScope.activeUserId);
    });
    expect(all, isEmpty);
  });
}
