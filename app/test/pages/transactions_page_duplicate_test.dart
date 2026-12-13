import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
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

  setUpAll(() async {
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir =
        Directory.systemTemp.createTempSync('kalix_tx_duplicate_');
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

  testWidgets('Dupliquer une transaction en crée une copie indépendante',
      (tester) async {
    await tester.runAsync(() async {
      final account = await AccountService.create(
        name: 'Compte courant',
        type: AccountType.checking,
        initialBalanceCents: 0,
      );
      await DatabaseService.instance.insertTransaction(
        Transaction(
          id: 'tx_original',
          amountCents: -1999,
          category: 'Alimentation',
          description: 'Courses de la semaine',
          date: DateTime(2026, 12, 1),
          type: TransactionType.expense,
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

    expect(find.text('Courses de la semaine'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 200));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 200));

    await tester.runAsync(() async {
      await tester.tap(find.text('Dupliquer'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Courses de la semaine'), findsNWidgets(2));

    late List<Transaction> all;
    await tester.runAsync(() async {
      all = await DatabaseService.instance
          .getTransactions(userId: AppScope.activeUserId);
    });
    expect(all, hasLength(2));
    expect(all.every((t) => t.amountCents == -1999), isTrue);
    expect(all.map((t) => t.id).toSet(), hasLength(2));
  });
}
