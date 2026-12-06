import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import 'package:kalix/models/account.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/finance_service.dart';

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

  late _MemoryKeyStore keyStore;
  late Directory tempDir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('tena_val_test_');
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = p.join(tempDir.path, 'test.db');
    keyStore = _MemoryKeyStore();
    CryptoService.debugSetKey(null);
    CryptoService.useKeyStore(keyStore);
  });

  tearDown(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = null;
    if (tempDir.existsSync()) {
      try { await tempDir.delete(recursive: true); } catch (_) {}
    }
  });

  group('AccountService - validation (champs vides / invalides)', () {
    test('nom vide rejete avec ACCOUNT_NAME_REQUIRED', () async {
      expect(
        () => AccountService.create(
          name: '   ',
          type: AccountType.checking,
          currency: 'EUR',
          userId: 'primary',
        ),
        throwsA(const TypeMatcher<AccountException>()),
      );
    });

    test('nom trop long rejete avec ACCOUNT_NAME_TOO_LONG', () async {
      expect(
        () => AccountService.create(
          name: 'A' * 81,
          type: AccountType.checking,
          currency: 'EUR',
          userId: 'primary',
        ),
        throwsA(const TypeMatcher<AccountException>()),
      );
    });

    test('devise invalide rejete avec ACCOUNT_CURRENCY_INVALID', () async {
      expect(
        () => AccountService.create(
          name: 'Compte',
          type: AccountType.checking,
          currency: 'EURO',
          userId: 'primary',
        ),
        throwsA(const TypeMatcher<AccountException>()),
      );
    });

    test('nom de 80 caractères accepte', () async {
      final acc = await AccountService.create(
        name: 'A' * 80,
        type: AccountType.checking,
        currency: 'EUR',
        userId: 'primary',
      );
      expect(acc.name, hasLength(80));
    });

    test('devise en minuscules normalisee en majuscules', () async {
      final acc = await AccountService.create(
        name: 'Compte',
        type: AccountType.checking,
        currency: 'eur',
        userId: 'primary',
      );
      expect(acc.currency, equals('EUR'));
    });
  });

  group('Transaction - robustesse des montants (centimes entiers)', () {
    test('montant nul (0 centime) persiste et se relit', () async {
      await DatabaseService.instance.insertTransaction(Transaction(
        id: 'zero',
        amountCents: 0,
        category: 'Test',
        description: 'nul',
        date: DateTime.utc(2026, 1, 1),
        type: TransactionType.expense,
      ));
      final txs = await DatabaseService.instance.getTransactions();
      expect(txs.single.amountCents, 0);
      expect(txs.single.amount, 0.0);
    });

    test('montant tres elevé pres de la borne entiere persiste', () async {
      final max = 2147483647; // int32 max en centimes (~21 M EUR)
      await DatabaseService.instance.insertTransaction(Transaction(
        id: 'max',
        amountCents: max,
        category: 'Test',
        description: 'eleve',
        date: DateTime.utc(2026, 1, 1),
        type: TransactionType.income,
      ));
      final txs = await DatabaseService.instance.getTransactions();
      expect(txs.single.amountCents, max);
    });

    test('montant negatif persiste (avoir / remboursement)', () async {
      await DatabaseService.instance.insertTransaction(Transaction(
        id: 'neg',
        amountCents: -5000,
        category: 'Test',
        description: 'negatif',
        date: DateTime.utc(2026, 1, 1),
        type: TransactionType.expense,
      ));
      final txs = await DatabaseService.instance.getTransactions();
      expect(txs.single.amountCents, -5000);
    });

    test('resume financer juste avec montants melanges (centimes exacts)', () async {
      await DatabaseService.instance.insertTransaction(Transaction(
        id: 'i1', amountCents: 100000, category: 'Salaire', description: 'x',
        date: DateTime.utc(2026, 2, 1), type: TransactionType.income,
      ));
      await DatabaseService.instance.insertTransaction(Transaction(
        id: 'e1', amountCents: 33333, category: 'Courses', description: 'x',
        date: DateTime.utc(2026, 2, 2), type: TransactionType.expense,
      ));
      final summary = await FinanceService.getSummaryForMonth(DateTime(2026, 2));
      expect(summary.income, 1000.0);
      expect(summary.expenses, 333.33);
      expect(summary.balance, 666.67);
    });

    test('IDs en double remplacent sans creer de doublon', () async {
      await DatabaseService.instance.insertTransaction(Transaction(
        id: 'dup', amountCents: 100, category: 'A', description: 'v1',
        date: DateTime.utc(2026, 3, 1), type: TransactionType.expense,
      ));
      await DatabaseService.instance.insertTransaction(Transaction(
        id: 'dup', amountCents: 500, category: 'B', description: 'v2',
        date: DateTime.utc(2026, 3, 1), type: TransactionType.expense,
      ));
      final txs = await DatabaseService.instance.getTransactions();
      expect(txs.length, 1);
      expect(txs.single.amountCents, 500);
      expect(txs.single.category, 'B');
    });
  });
}
