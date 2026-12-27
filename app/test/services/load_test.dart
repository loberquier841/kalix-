import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/financial_score.dart';
import 'package:kalix/services/transaction_tools.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

/// Grosse base : 10 000 opérations chiffrées, lues puis calculées.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('10 000 opérations restent utilisables', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    CryptoService.useKeyStore(MemoryKeyStore());
    final dir = Directory.systemTemp.createTempSync('kalix_load_');
    DatabaseService.testDatabasePath = '${dir.path}/load.db';
    await DatabaseService.resetAndDeleteTestDatabase();
    final db = DatabaseService.instance;
    for (var i = 0; i < 10000; i++) {
      await db.insertTransaction(Transaction(
          id: 't$i',
          amountCents: 100 + i % 5000,
          category: 'Cat ${i % 20}',
          description: 'Achat ${i % 300}',
          date: DateTime(2026, 1, 1).add(Duration(hours: i)),
          type: TransactionType.expense));
    }
    final watch = Stopwatch()..start();
    final all = await db.getTransactions();
    final read = watch.elapsedMilliseconds;
    probableDuplicates(all.first, all);
    FinancialScore.compute(
        transactions: all,
        debtCents: 0,
        monthlyBudgets: const {},
        now: DateTime(2027, 2, 1));
    // ignore: avoid_print
    print('lecture ${read} ms, total ${watch.elapsedMilliseconds} ms');
    expect(all, hasLength(10000));
    expect(watch.elapsed, lessThan(const Duration(seconds: 15)));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
