import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/models/transaction.dart' as model;
import 'package:kalix/pages/transactions_page.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/memory_key_store.dart';

/// Avant ce correctif, `TransactionsPage` ne triait que par date (catalogue
/// KALIX-F06651–06700, INCOMPLET). Vérifie que le tri par montant place
/// bien la plus grosse dépense en tête quand « Plus récentes d'abord » est
/// actif (montants décroissants), indépendamment de la date de chacune.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = Directory.systemTemp.createTempSync('kalix_tx_sort_');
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

  testWidgets('trier par montant classe la plus grosse dépense en premier',
      (tester) async {
    await tester.runAsync(() async {
      final account = await AccountService.create(
        name: 'Compte courant',
        type: AccountType.checking,
        initialBalanceCents: 0,
      );
      final db = DatabaseService.instance;
      await db.insertTransaction(
        model.Transaction(
          id: 'tx_small',
          amountCents: -500,
          category: 'Alimentation',
          description: 'Petit achat',
          date: DateTime(2026, 12, 12),
          type: model.TransactionType.expense,
          accountId: account.id,
        ),
        userId: AppScope.activeUserId,
      );
      await db.insertTransaction(
        model.Transaction(
          id: 'tx_big',
          amountCents: -9000,
          category: 'Alimentation',
          description: 'Gros achat',
          date: DateTime(2026, 12, 1),
          type: model.TransactionType.expense,
          accountId: account.id,
        ),
        userId: AppScope.activeUserId,
      );
      await tester.pumpWidget(const MaterialApp(home: TransactionsPage()));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    // Par défaut (tri par date, plus récentes d'abord) : petit achat en tête.
    expect(
      tester
          .widgetList<Text>(find.text('Petit achat').hitTestable())
          .isNotEmpty,
      isTrue,
    );

    await tester.runAsync(() async {
      await tester.tap(find.byIcon(Icons.sort));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 200));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 200));

    await tester.runAsync(() async {
      await tester.tap(find.text('Montant').last);
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    final listTiles = tester.widgetList<ListTile>(find.byType(ListTile));
    final titles = listTiles
        .map((tile) => (tile.title as Text).data)
        .toList(growable: false);
    expect(titles.first, 'Gros achat');
  });
}
