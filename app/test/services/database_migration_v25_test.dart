import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/finance_entry.dart';
import 'package:kalix/models/loan_terms.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

class _MemoryKeyStore implements SecretKeyStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String keyBase64) async => value = keyBase64;
  @override
  Future<void> delete() async => value = null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('kalix_v25_');
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = p.join(dir.path, 'v25.db');
    CryptoService.debugSetKey(null);
    CryptoService.useKeyStore(_MemoryKeyStore());
  });

  tearDown(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = null;
    await dir.delete(recursive: true);
  });

  test('v24 vers v25 : le patrimoine existant est conservé', () async {
    const entry = FinanceEntry(
      id: 'e1',
      kind: FinanceEntryKind.liability,
      subtype: 'loan',
      name: 'Prêt auto',
      amountCents: 500000,
      createdAt: '2026-01-01T00:00:00Z',
      updatedAt: '2026-01-01T00:00:00Z',
    );
    await DatabaseService.instance.insertFinanceEntry(entry);
    // Retour à la structure v24 : sans la colonne du prêt.
    final db = await DatabaseService.instance.database;
    await db.execute('ALTER TABLE finance_entries DROP COLUMN loan_terms');
    await db.execute('PRAGMA user_version = 24');
    await DatabaseService.closeForTest();

    final kept = (await DatabaseService.instance.getFinanceEntries()).single;
    expect(kept.name, 'Prêt auto');
    expect(kept.amountCents, 500000);
    expect(kept.loan, isNull);

    await DatabaseService.instance.updateFinanceEntry(kept.copyWith(
        loan: LoanTerms(
            principalCents: 1000000,
            rateBps: 400,
            months: 48,
            firstPayment: DateTime(2026, 2, 1))));
    final again = (await DatabaseService.instance.getFinanceEntries()).single;
    expect(again.loan!.months, 48);
  });

  test('v25 vers v26 : remboursements et historique', () async {
    const entry = FinanceEntry(
      id: 'd1',
      kind: FinanceEntryKind.liability,
      subtype: 'debt',
      name: 'Prêt d’un proche',
      amountCents: 10000,
      initialAmountCents: 10000,
      createdAt: '2026-01-01T00:00:00Z',
      updatedAt: '2026-01-01T00:00:00Z',
    );
    await DatabaseService.instance.insertFinanceEntry(entry);
    final db = await DatabaseService.instance.database;
    await db.execute('ALTER TABLE finance_entries DROP COLUMN repayments');
    await db.execute('DROP TABLE transaction_history');
    await db.execute('PRAGMA user_version = 25');
    await DatabaseService.closeForTest();

    final kept = (await DatabaseService.instance.getFinanceEntries()).single;
    await DatabaseService.instance.updateFinanceEntry(kept.copyWith(repayments: [
      Repayment(DateTime(2026, 2, 1), 3000),
      Repayment(DateTime(2026, 3, 1), 2000),
    ]));
    final again = (await DatabaseService.instance.getFinanceEntries()).single;
    expect(again.outstandingCents, 5000);

    final tx = Transaction(
        id: 't',
        amountCents: 1000,
        category: 'Courses',
        description: 'Magasin',
        date: DateTime(2026, 4, 1),
        type: TransactionType.expense);
    await DatabaseService.instance.insertTransaction(tx);
    await DatabaseService.instance
        .updateTransaction(tx.copyWith(amountCents: 1500));
    final history =
        await DatabaseService.instance.getTransactionHistory('t');
    expect(history.single.changes, contains('Montant'));
    await DatabaseService.instance.purgeTransaction('t');
    expect(await DatabaseService.instance.getTransactionHistory('t'), isEmpty);
  });
}
