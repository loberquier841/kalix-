import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/models/banking/bank_transaction.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/pages/bank_transactions_review_page.dart';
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
        Directory.systemTemp.createTempSync('kalix_bank_tx_review_');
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

  Future<Account> makeAccount() => AccountService.create(
        name: 'Compte courant',
        type: AccountType.checking,
        initialBalanceCents: 0,
      );

  Future<BankTransaction> insertImported(String accountId) async {
    final tx = BankTransaction(
      id: 'bt_${DateTime.now().microsecondsSinceEpoch}',
      accountId: accountId,
      transactionDate: DateTime(2026, 12, 10),
      amountCents: -3250,
      label: 'Supermarché Dupont',
      type: BankTransactionType.cardPayment,
      source: BankTransactionSource.provider,
      fingerprint: 'fp_${DateTime.now().microsecondsSinceEpoch}',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await DatabaseService.instance.insertBankTransaction(tx);
    return tx;
  }

  testWidgets(
      'affiche une opération importée et la transforme en transaction en l’acceptant',
      (tester) async {
    late Account account;
    await tester.runAsync(() async {
      account = await makeAccount();
      await insertImported(account.id);
      await tester.pumpWidget(MaterialApp(
        home: BankTransactionsReviewPage(
          accountId: account.id,
          accountName: account.name,
        ),
      ));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Supermarché Dupont'), findsOneWidget);
    expect(find.text('À valider'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Accepter'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Déjà acceptées'), findsOneWidget);
    expect(find.byTooltip('Accepter'), findsNothing);

    late List<Transaction> created;
    late List<BankTransaction> bankRows;
    await tester.runAsync(() async {
      created = await AccountService.transactionsFor(account.id);
      bankRows = await DatabaseService.instance
          .getBankTransactions(accountId: account.id);
    });
    expect(created, hasLength(1));
    // Les dépenses sont positives partout : un montant négatif réduirait le total.
    expect(created.first.amountCents, 3250);
    expect(created.first.description, 'Supermarché Dupont');
    expect(bankRows.single.linkedTransactionId, created.first.id);
    expect(bankRows.single.status, BankTransactionStatus.reconciled);
  });

  testWidgets('ignorer une opération la retire de la liste sans créer de transaction',
      (tester) async {
    late Account account;
    await tester.runAsync(() async {
      account = await makeAccount();
      await insertImported(account.id);
      await tester.pumpWidget(MaterialApp(
        home: BankTransactionsReviewPage(
          accountId: account.id,
          accountName: account.name,
        ),
      ));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Ignorer'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Supermarché Dupont'), findsNothing);
    late List<Transaction> created;
    await tester.runAsync(() async {
      created = await AccountService.transactionsFor(account.id);
    });
    expect(created, isEmpty);
  });

  testWidgets(
      'renommer le libellé conserve le libellé d’origine de la banque (KALIX-F03801–03850)',
      (tester) async {
    late Account account;
    await tester.runAsync(() async {
      account = await makeAccount();
      await insertImported(account.id);
      await tester.pumpWidget(MaterialApp(
        home: BankTransactionsReviewPage(
          accountId: account.id,
          accountName: account.name,
        ),
      ));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Renommer'));
      await tester.pump();
    });
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'Courses de la semaine');
    await tester.runAsync(() async {
      await tester.tap(find.text('Enregistrer'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Courses de la semaine'), findsOneWidget);
    expect(find.textContaining('Libellé banque : Supermarché Dupont'),
        findsOneWidget);

    late List<BankTransaction> bankRows;
    await tester.runAsync(() async {
      bankRows = await DatabaseService.instance
          .getBankTransactions(accountId: account.id);
    });
    expect(bankRows.single.label, 'Courses de la semaine');
    expect(bankRows.single.originalLabel, 'Supermarché Dupont');
  });
}
