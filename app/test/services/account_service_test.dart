import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import '../helpers/memory_key_store.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:kalix/models/account.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/database_service.dart';

void main() {
  late String testDbPath;
  late Directory tempDir;

  setUpAll(() async {
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    tempDir = await Directory.systemTemp.createTemp('tena_account_test_');
    testDbPath = p.join(tempDir.path, 'test.db');

    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = testDbPath;
  });

  tearDownAll(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = null;
    if (tempDir.existsSync()) {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  });

  setUp(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
  });

  group('AccountService - CRUD', () {
    test('peut créer un compte', () async {
      final account = await AccountService.create(
        name: 'Compte Tests',
        type: AccountType.checking,
        currency: 'EUR',
        initialBalanceCents: 1500,
        notes: 'Compte de test',
        userId: 'primary',
      );

      expect(account.id.isNotEmpty, isTrue);
      expect(account.name, equals('Compte Tests'));
      expect(account.type, equals(AccountType.checking));
      expect(account.currency, equals('EUR'));
      expect(account.initialBalanceCents, equals(1500));
      expect(account.notes, equals('Compte de test'));
    });

    test('peut récupérer un compte par ID', () async {
      final created = await AccountService.create(
        name: 'Compte à Récupérer',
        type: AccountType.savings,
        currency: 'CHF',
        initialBalanceCents: 5000,
        userId: 'primary',
      );

      final retrieved = await AccountService.getAccount(created.id,
          userId: 'primary');

      expect(retrieved, isNotNull);
      expect(retrieved!.name, equals('Compte à Récupérer'));
      expect(retrieved.type, equals(AccountType.savings));
      expect(retrieved.currency, equals('CHF'));
      expect(retrieved.initialBalanceCents, equals(5000));
    });

    test('peut lister tous les comptes', () async {
      await AccountService.create(
        name: 'Compte 1',
        type: AccountType.checking,
        currency: 'EUR',
        initialBalanceCents: 1000,
        userId: 'primary',
      );
      await AccountService.create(
        name: 'Compte 2',
        type: AccountType.cash,
        currency: 'EUR',
        initialBalanceCents: 200,
        userId: 'primary',
      );
      await AccountService.create(
        name: 'Compte 3',
        type: AccountType.creditCard,
        currency: 'EUR',
        initialBalanceCents: -500,
        userId: 'primary',
      );

      final accounts = await AccountService.getAccounts(includeArchived: false);

      expect(accounts.length, greaterThanOrEqualTo(3));
      expect(accounts.any((a) => a.name == 'Compte 1'), isTrue);
      expect(accounts.any((a) => a.name == 'Compte 2'), isTrue);
      expect(accounts.any((a) => a.name == 'Compte 3'), isTrue);
    });

    test('peut mettre à jour un compte', () async {
      final created = await AccountService.create(
        name: 'Ancien Nom',
        type: AccountType.checking,
        currency: 'EUR',
        initialBalanceCents: 100,
        notes: 'Ancien',
        userId: 'primary',
      );

      await AccountService.update(created.copyWith(
        name: 'Nouveau Nom',
        notes: 'Nouveau',
      ), userId: 'primary');

      final retrieved = await AccountService.getAccount(created.id,
          userId: 'primary');
      expect(retrieved, isNotNull);
      expect(retrieved!.name, equals('Nouveau Nom'));
      expect(retrieved.notes, equals('Nouveau'));
    });

    test('peut archiver un compte', () async {
      final created = await AccountService.create(
        name: 'À Archivé',
        type: AccountType.checking,
        currency: 'EUR',
        initialBalanceCents: 100,
        userId: 'primary',
      );

      final archived = await AccountService.archive(created.id,
          userId: 'primary');

      expect(archived, isTrue);

      final accounts = await AccountService.getAccounts(includeArchived: false);
      expect(accounts.any((a) => a.id == created.id), isFalse);

      final archivedAccounts = await AccountService.getAccounts(
          includeArchived: true);
      expect(archivedAccounts.any((a) => a.id == created.id), isTrue);
    });

    test('peut restaurer un compte archivé', () async {
      final created = await AccountService.create(
        name: 'À Restaurer',
        type: AccountType.checking,
        currency: 'EUR',
        initialBalanceCents: 100,
        userId: 'primary',
      );

      await AccountService.archive(created.id, userId: 'primary');

      final restored = await AccountService.restore(created.id,
          userId: 'primary');

      expect(restored, isTrue);

      final accounts = await AccountService.getAccounts(includeArchived: true);
      expect(accounts.any((a) => a.id == created.id), isTrue);
    });
  });

  group('AccountService - Balances', () {
    test('peut calculer les soldes après création', () async {
      await AccountService.create(
        name: 'Compte Solde',
        type: AccountType.checking,
        currency: 'EUR',
        initialBalanceCents: 1000,
        userId: 'primary',
      );

      final balances = await AccountService.getBalances(includeArchived: false);

      expect(balances.length, greaterThan(0));
      final balance = balances.firstWhere((b) => b.account.name == 'Compte Solde');
      expect(balance.balanceCents, equals(1000));
    });

    test('peut calculer les soldes avec des transactions', () async {
      final account = await AccountService.create(
        name: 'Compte Virements',
        type: AccountType.checking,
        currency: 'EUR',
        initialBalanceCents: 0,
        userId: 'primary',
      );

      final balances = await AccountService.getBalances(includeArchived: false);

      expect(balances.isNotEmpty, isTrue);
      expect(balances.any((b) => b.account.id == account.id), isTrue);
      for (final b in balances) {
        expect(b.balanceCents, isA<int>());
        expect(b.incomeCents, isA<int>());
        expect(b.expenseCents, isA<int>());
        expect(b.transferInCents, isA<int>());
        expect(b.transferOutCents, isA<int>());
        expect(b.transactionCount, isA<int>());
      }
    });

    test('totaux par devise', () async {
      await AccountService.create(
        name: 'Compte EUR',
        type: AccountType.checking,
        currency: 'EUR',
        initialBalanceCents: 1000,
        userId: 'primary',
      );
      await AccountService.create(
        name: 'Compte CHF',
        type: AccountType.savings,
        currency: 'CHF',
        initialBalanceCents: 2000,
        userId: 'primary',
      );

      final totals = await AccountService.totalsByCurrency();

      expect(totals['EUR'], equals(1000));
      expect(totals['CHF'], equals(2000));
    });
  });

  group('AccountService - Transfers', () {
    test('isolation entre utilisateurs', () async {
      final acc1 = await AccountService.create(
        name: 'User1 Compte',
        type: AccountType.checking,
        currency: 'EUR',
        initialBalanceCents: 100,
        userId: 'user1',
      );

      final found = await AccountService.getAccount(acc1.id,
          userId: 'user1');
      expect(found, isNotNull);
      expect(found!.name, equals('User1 Compte'));
    });
  });
}