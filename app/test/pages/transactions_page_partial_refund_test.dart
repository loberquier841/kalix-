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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = Directory.systemTemp.createTempSync('kalix_tx_partial_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dir.path,
    );
    DatabaseService.testDatabasePath = p.join(dir.path, 'test.db');
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppScope.resetForTest();
    await AppScope.init();
    await DatabaseService.resetAndDeleteTestDatabase();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('rembourser une partie d’une dépense, jamais plus qu’elle',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late String accountId;
    await tester.runAsync(() async {
      final account = await AccountService.create(
          name: 'Courant', type: AccountType.checking, initialBalanceCents: 0);
      accountId = account.id;
      await DatabaseService.instance.insertTransaction(
        Transaction(
          id: 'depense',
          amountCents: 8000,
          category: 'Alimentation',
          description: 'Chaussures',
          date: DateTime.now(),
          type: TransactionType.expense,
          accountId: accountId,
        ),
        userId: AppScope.activeUserId,
      );
    });

    await tester.pumpWidget(const MaterialApp(home: TransactionsPage()));
    await settle(tester);

    await tester.tap(find.byType(PopupMenuButton<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rembourser'));
    await settle(tester);

    final amount = find.widgetWithText(TextFormField, 'Montant');
    await tester.enterText(amount, '95');
    await tester.tap(find.text('Ajouter').last);
    await settle(tester);
    expect(find.text('Le remboursement ne peut pas dépasser la dépense.'),
        findsOneWidget);

    await tester.enterText(amount, '30');
    await tester.tap(find.text('Ajouter').last);
    await settle(tester);

    late List<Transaction> all;
    await tester.runAsync(() async {
      all = await DatabaseService.instance
          .getTransactions(userId: AppScope.activeUserId);
    });
    final refund = all.singleWhere((t) => t.type == TransactionType.refund);
    expect(refund.amountCents, 3000);
    expect(refund.accountId, accountId);
    expect(refund.category, 'Alimentation');
    expect(refund.description, 'Remboursement : Chaussures');
    expect(all.singleWhere((t) => t.id == 'depense').amountCents, 8000);
    expect(refund.refundOf, 'depense');

    // Il reste 50 € remboursables : 60 € de plus sont refusés.
    final expenseTile = find.ancestor(
        of: find.text('Chaussures'), matching: find.byType(ListTile));
    await tester.tap(find.descendant(
        of: expenseTile, matching: find.byType(PopupMenuButton<String>)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rembourser'));
    await settle(tester);
    await tester.enterText(amount, '60');
    await tester.tap(find.text('Ajouter').last);
    await settle(tester);
    expect(find.text('Le remboursement ne peut pas dépasser la dépense.'),
        findsOneWidget);
  });

  testWidgets('une transaction d’un compte archivé reste modifiable',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await AccountService.create(
          name: 'Courant', type: AccountType.checking, initialBalanceCents: 0);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final old = await AccountService.create(
          name: 'Ancien', type: AccountType.savings, initialBalanceCents: 0);
      await AccountService.update(old.copyWith(isArchived: true));
      await DatabaseService.instance.insertTransaction(
        Transaction(
          id: 'vieille',
          amountCents: 1500,
          category: 'Alimentation',
          description: 'Vieille',
          date: DateTime.now(),
          type: TransactionType.expense,
          accountId: old.id,
        ),
        userId: AppScope.activeUserId,
      );
    });

    await tester.pumpWidget(const MaterialApp(home: TransactionsPage()));
    await settle(tester);

    await tester.tap(find.byType(PopupMenuButton<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Modifier'));
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Ancien'), findsOneWidget);
  });

  testWidgets('le plafond d’une catégorie s’applique aussi en modifiant le montant',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final account = await AccountService.create(
          name: 'Courant', type: AccountType.checking, initialBalanceCents: 0);
      await DatabaseService.instance.insertCategory(
        Category(
          id: 'plafonnee',
          name: 'Sorties',
          userId: AppScope.activeUserId,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          validationRules: const CategoryValidationRules(maxAmountCents: 5000),
        ),
      );
      await DatabaseService.instance.insertTransaction(
        Transaction(
          id: 'sortie',
          amountCents: 2000,
          category: 'Sorties',
          description: 'Cinéma',
          date: DateTime.now(),
          type: TransactionType.expense,
          accountId: account.id,
        ),
        userId: AppScope.activeUserId,
      );
    });

    await tester.pumpWidget(const MaterialApp(home: TransactionsPage()));
    await settle(tester);

    await tester.tap(find.byType(PopupMenuButton<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Modifier'));
    await settle(tester);

    // Seul le montant change : la catégorie n'est pas re-sélectionnée.
    await tester.enterText(find.widgetWithText(TextFormField, 'Montant'), '900');
    await tester.tap(find.text('Enregistrer'));
    await settle(tester);

    late List<Transaction> all;
    await tester.runAsync(() async {
      all = await DatabaseService.instance
          .getTransactions(userId: AppScope.activeUserId);
    });
    expect(all.single.amountCents, 2000);
  });
}
