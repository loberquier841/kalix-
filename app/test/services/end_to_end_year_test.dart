import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/backup_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

/// Un an d'usage : deux comptes, salaires, dépenses, remboursements et
/// virements. Les soldes attendus sont calculés ici, indépendamment de l'app,
/// puis revérifiés après sauvegarde, perte de la base et restauration.
void main() {
  test('les soldes d’un an de données sont exacts, avant et après restauration', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    AppScope.resetForTest();
    await AppScope.init();
    useMemoryKeyStore();
    final dir = await Directory.systemTemp.createTemp('kalix_e2e_');
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = p.join(dir.path, 'test.db');
    BackupService.testBackupDirectory = dir.path;
    addTearDown(() async {
      await DatabaseService.resetAndDeleteTestDatabase();
      DatabaseService.testDatabasePath = null;
      BackupService.testBackupDirectory = null;
      await dir.delete(recursive: true);
    });

    final current = await AccountService.create(
        name: 'Courant', type: AccountType.checking, initialBalanceCents: 120050);
    await Future<void>.delayed(const Duration(milliseconds: 2));
    final savings = await AccountService.create(
        name: 'Placement',
        type: AccountType.termDeposit,
        initialBalanceCents: 500000,
        maturityDate: DateTime(2028, 6, 30),
        interestRateBps: 325);
    final expected = {current.id: 120050, savings.id: 500000};

    var n = 0;
    Future<void> add(int cents, TransactionType type, String account,
        {String? to, required int month}) async {
      await DatabaseService.instance.insertTransaction(Transaction(
        id: 'e2e-${n++}',
        amountCents: cents,
        category: 'Test',
        description: '${type.name} $month',
        date: DateTime(2025, month, 10),
        type: type,
        accountId: account,
        transferAccountId: to,
      ));
      switch (type) {
        case TransactionType.income:
        case TransactionType.refund:
          expected[account] = expected[account]! + cents;
        case TransactionType.expense:
          expected[account] = expected[account]! - cents;
        case TransactionType.transfer:
          expected[account] = expected[account]! - cents;
          expected[to!] = expected[to]! + cents;
      }
    }

    for (var month = 1; month <= 12; month++) {
      await add(235075, TransactionType.income, current.id, month: month);
      await add(30000, TransactionType.transfer, current.id, to: savings.id, month: month);
      for (var i = 0; i < 25; i++) {
        await add(1337 + i * 101, TransactionType.expense, current.id, month: month);
      }
      await add(4210, TransactionType.refund, current.id, month: month);
      if (month % 4 == 0) {
        await add(75000, TransactionType.transfer, savings.id, to: current.id, month: month);
      }
    }

    Future<Map<String, int>> balances() async => {
          for (final b in await AccountService.getBalances())
            if (expected.containsKey(b.account.id)) b.account.id: b.balanceCents,
        };

    expect(await balances(), expected);

    final file = File(p.join(dir.path, 'annee.tenabackup'));
    await file.writeAsString(await BackupService.createBackupJson(encrypt: false));
    await DatabaseService.resetAndDeleteTestDatabase();

    final result = await BackupService.restoreFromFileDetailed(file);
    expect(result.success, isTrue);
    expect(await DatabaseService.instance.getTransactions(), hasLength(n));
    expect(await balances(), expected);

    final term = await DatabaseService.instance.getAccount(savings.id);
    expect(term?.maturityDate, DateTime(2028, 6, 30));
    expect(term?.interestRateBps, 325);
  });
}
