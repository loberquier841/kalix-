import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/models/category.dart';
import 'package:kalix/models/period_budget.dart';
import 'package:kalix/models/recurring_transaction.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/linked_sync_service.dart';
import 'package:kalix/services/wifi_transfer_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

void main() {
  group('canal chiffré', () {
    const code = 'ABCDEFGH12345678';
    late SyncHost host;
    late List<Map<String, dynamic>> received;

    setUp(() async {
      received = [];
      host = await SyncHost.start(
        code: code,
        port: 0,
        snapshot: () async => {'from': 'hôte'},
        apply: (data) async {
          received.add(data);
          return 1;
        },
      );
    });
    tearDown(() => host.stop());

    test('les données passent dans les deux sens', () async {
      Map<String, dynamic>? answer;
      final changed = await SyncClient.syncOnce(
        address: '127.0.0.1:${host.port}',
        code: code,
        snapshot: () async => {'from': 'téléphone'},
        apply: (data) async {
          answer = data;
          return 3;
        },
      );
      expect(changed, 3);
      expect(received, [{'from': 'téléphone'}]);
      expect(answer, {'from': 'hôte'});
    });

    test('un mauvais code ne lit et n’écrit rien', () async {
      await expectLater(
        SyncClient.syncOnce(
          address: '127.0.0.1:${host.port}',
          code: 'ZZZZZZZZZZZZZZZZ',
          snapshot: () async => {},
          apply: (_) async => fail('aucune réponse ne doit être appliquée'),
        ),
        throwsA(isA<WifiTransferException>()),
      );
      expect(received, isEmpty);
    });

    Future<int> post(List<int> body) async {
      final client = HttpClient();
      final request = await client.postUrl(
          Uri.parse('http://127.0.0.1:${host.port}${SyncChannel.path}'));
      request.add(body);
      final response = await request.close();
      await response.drain<void>();
      client.close();
      return response.statusCode;
    }

    test('une requête rejouée est refusée', () async {
      final body = await SyncChannel.seal(
        code,
        {'nonce': 'n1', 'sentAt': DateTime.now().toUtc().toIso8601String(), 'data': <String, dynamic>{}},
        'request',
      );
      expect(await post(body), 200);
      expect(await post(body), 409);
      expect(received, hasLength(1));
    });

    test('une requête trop ancienne est refusée', () async {
      final body = await SyncChannel.seal(
        code,
        {
          'nonce': 'n2',
          'sentAt': DateTime.now().toUtc().subtract(const Duration(hours: 1)).toIso8601String(),
          'data': <String, dynamic>{},
        },
        'request',
      );
      expect(await post(body), 409);
      expect(received, isEmpty);
    });

    test('une adresse publique est refusée avant toute connexion', () async {
      await expectLater(
        SyncClient.syncOnce(
          address: '8.8.8.8:47653',
          code: code,
          snapshot: () async => {},
          apply: (_) async => 0,
        ),
        throwsA(isA<WifiTransferException>()),
      );
    });
  });

  group('fusion de deux bases', () {
    late Directory dir;
    final db = DatabaseService.instance;

    Future<void> device(String name) async {
      DatabaseService.resetForTesting();
      DatabaseService.testDatabasePath = p.join(dir.path, '$name.db');
      await db.database;
    }

    setUp(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({});
      AppScope.resetForTest();
      await AppScope.init();
      useMemoryKeyStore();
      dir = await Directory.systemTemp.createTemp('kalix_sync_');
      await DatabaseService.resetAndDeleteTestDatabase();
      await device('mac');
    });
    tearDown(() async {
      await DatabaseService.resetAndDeleteTestDatabase();
      DatabaseService.testDatabasePath = null;
      await dir.delete(recursive: true);
    });

    Transaction tx(String description) => Transaction(
          id: 'pain',
          amountCents: 150,
          category: 'Alimentation',
          description: description,
          date: DateTime(2026, 12, 16),
          type: TransactionType.expense,
          tags: const ['matin'],
        );

    test('ajout, modification puis suppression se propagent', () async {
      await db.insertTransaction(tx('Pain'));
      final created = await db.syncSnapshot();

      await device('android');
      expect(await db.applySyncSnapshot(created), greaterThan(0));
      expect((await db.getTransactions()).single.description, 'Pain');
      expect((await db.getTransactions()).single.tags, ['matin']);

      await Future<void>.delayed(const Duration(milliseconds: 5));
      await db.updateTransaction(tx('Pain complet'));
      final edited = await db.syncSnapshot();

      await device('mac');
      await db.applySyncSnapshot(edited);
      expect((await db.getTransactions()).single.description, 'Pain complet');

      await Future<void>.delayed(const Duration(milliseconds: 5));
      await db.deleteTransaction('pain');
      final deleted = await db.syncSnapshot();

      await device('android');
      await db.applySyncSnapshot(deleted);
      expect(await db.getTransactions(), isEmpty);
    });

    test('une version plus ancienne n’écrase pas une plus récente', () async {
      await db.insertTransaction(tx('ancienne'));
      final old = await db.syncSnapshot();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await db.updateTransaction(tx('récente'));

      await db.applySyncSnapshot(old);
      expect((await db.getTransactions()).single.description, 'récente');
    });

    test('rejouer le même instantané ne change rien', () async {
      await db.insertTransaction(tx('Pain'));
      final snapshot = await db.syncSnapshot();
      expect(await db.applySyncSnapshot(snapshot), 0);
    });

    test('les comptes suivent', () async {
      final account = await AccountService.create(
          name: 'Livret A', type: AccountType.savings, initialBalanceCents: 4200);
      final snapshot = await db.syncSnapshot(userId: AppScope.activeUserId);
      await device('android');
      await db.applySyncSnapshot(snapshot, userId: AppScope.activeUserId);
      final copy = await db.getAccount(account.id, userId: AppScope.activeUserId);
      expect(copy?.name, 'Livret A');
      expect(copy?.initialBalanceCents, 4200);
    });

    test('un appareil neuf n’écrase pas le compte principal déjà réglé',
        () async {
      final account = (await db.getAccount('default'))!;
      await db.updateAccount(account.copyWith(
          name: 'Crédit Agricole',
          initialBalanceCents: 50000,
          updatedAt: DateTime.now()));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      await device('android');
      final fresh = await db.syncSnapshot();

      await device('mac');
      await db.applySyncSnapshot(fresh);
      final kept = await db.getAccount('default');
      expect(kept?.name, 'Crédit Agricole');
      expect(kept?.initialBalanceCents, 50000);
    });

    test('un appareil neuf reçoit le compte principal réglé, même plus ancien',
        () async {
      final account = (await db.getAccount('default'))!;
      await db.updateAccount(account.copyWith(
          name: 'Crédit Agricole',
          initialBalanceCents: 50000,
          updatedAt: DateTime.now()));
      final configured = await db.syncSnapshot();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      await device('android');
      await db.database;
      await db.applySyncSnapshot(configured);
      expect((await db.getAccount('default'))?.initialBalanceCents, 50000);
    });

    Future<void> tick() =>
        Future<void>.delayed(const Duration(milliseconds: 20));

    test('budgets : création, changement et suppression suivent', () async {
      await db.setCategoryBudget('Loisirs', 120);
      final created = await db.syncSnapshot();
      await device('android');
      await db.applySyncSnapshot(created);
      expect(await db.getCategoryBudget('Loisirs'), 120);
      expect(await db.applySyncSnapshot(created), 0);

      await tick();
      await db.deleteCategoryBudget('Loisirs');
      final deleted = await db.syncSnapshot();
      await device('mac');
      await db.applySyncSnapshot(deleted);
      expect(await db.getCategoryBudget('Loisirs'), 0);
    });

    test('objectifs : création et suppression suivent', () async {
      await db.insertGoal(const GoalEntry(
          id: 'velo', name: 'Vélo', targetCents: 90000, savedCents: 1000,
          createdAt: '', updatedAt: ''));
      final created = await db.syncSnapshot();
      await device('android');
      await db.applySyncSnapshot(created);
      expect((await db.getGoals()).single.name, 'Vélo');

      await tick();
      await db.deleteGoal('velo');
      final deleted = await db.syncSnapshot();
      await device('mac');
      await db.applySyncSnapshot(deleted);
      expect(await db.getGoals(), isEmpty);
    });

    test('plafonds : un seul par catégorie, et la suppression suit', () async {
      await db.setPeriodBudget('Loisirs', BudgetPeriod.weekly, 5000);
      final mac = await db.syncSnapshot();
      await tick();
      await device('android');
      await db.setPeriodBudget('Loisirs', BudgetPeriod.weekly, 7000);
      await db.applySyncSnapshot(mac);
      expect((await db.getPeriodBudgets()).single.amountCents, 7000);
      final newer = await db.syncSnapshot();

      await device('mac');
      await db.applySyncSnapshot(newer);
      expect((await db.getPeriodBudgets()).single.amountCents, 7000);

      await tick();
      await db.deletePeriodBudget((await db.getPeriodBudgets()).single.id);
      final deleted = await db.syncSnapshot();
      await device('android');
      await db.applySyncSnapshot(deleted);
      expect(await db.getPeriodBudgets(), isEmpty);
    });

    final born = DateTime.utc(2026, 1, 1);
    Category category(String id, String name,
            {String color = '#111111', DateTime? updated, String? parent}) =>
        Category(
          id: id,
          name: name,
          color: color,
          parentId: parent,
          userId: 'primary',
          createdAt: born,
          updatedAt: updated ?? born,
        );

    test('catégories : même nom, identifiants différents, pas de doublon',
        () async {
      await db.insertCategory(category('mac_loisirs', 'Plongée',
          color: '#ff0000', updated: DateTime.utc(2026, 6, 1)));
      final mac = await db.syncSnapshot();

      await device('android');
      await db.insertCategory(category('tel_loisirs', 'Plongée'));
      await db.applySyncSnapshot(mac);
      final merged = (await db.getCategories()).singleWhere((c) => c.name == 'Plongée');
      expect(merged.id, 'tel_loisirs');
      expect(merged.color, '#ff0000');
      expect(await db.applySyncSnapshot(mac), 0);
    });

    test('catégories : une catégorie jamais modifiée n’écrase pas une réglée',
        () async {
      await db.insertCategory(category('tel', 'Plongée'));
      final fresh = await db.syncSnapshot();
      await device('android');
      await db.insertCategory(category('mac', 'Plongée',
          color: '#00ff00', updated: DateTime.utc(2026, 6, 1)));
      await db.applySyncSnapshot(fresh);
      expect((await db.getCategories()).singleWhere((c) => c.name == 'Plongée').color, '#00ff00');
    });

    test('catégories : une sous-catégorie retrouve son parent local', () async {
      await db.insertCategory(category('mac_loisirs', 'Plongée'));
      await db.insertCategory(
          category('mac_cine', 'Cinéma', parent: 'mac_loisirs'));
      final mac = await db.syncSnapshot();
      await device('android');
      await db.insertCategory(category('tel_loisirs', 'Plongée'));
      await db.applySyncSnapshot(mac);
      final child =
          (await db.getCategories()).singleWhere((c) => c.name == 'Cinéma');
      expect(child.parentId, 'tel_loisirs');
    });

    test('abonnements : création et suppression suivent', () async {
      await db.insertRecurringTransaction(RecurringTransaction(
        id: 'netflix',
        name: 'Netflix',
        amountCents: 1349,
        category: 'Loisirs',
        type: TransactionType.expense,
        accountId: 'default',
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime.utc(2027, 1, 5),
        nextGenerationDate: DateTime.utc(2027, 1, 5),
        userId: 'primary',
        createdAt: born,
        updatedAt: born,
      ));
      final created = await db.syncSnapshot();
      await device('android');
      await db.applySyncSnapshot(created);
      expect((await db.getRecurringTransactions()).single.name, 'Netflix');

      await db.deleteRecurringTransaction('netflix');
      final deleted = await db.syncSnapshot();
      await device('mac');
      await db.applySyncSnapshot(deleted);
      expect(await db.getRecurringTransactions(), isEmpty);
    });

    test('un instantané invalide ne laisse rien à moitié écrit', () async {
      await expectLater(
        db.applySyncSnapshot({
          'transactions': [
            {'id': 'ok', 'amountCents': 1, 'category': 'x', 'description': 'x', 'date': '2026-01-01', 'type': 'expense'},
            {'id': 'cassé', 'amountCents': 1, 'category': 'x', 'description': 'x', 'date': '2026-01-01', 'type': 'inconnu'},
          ],
        }),
        throwsA(anything),
      );
      expect(await db.getTransactions(), isEmpty);
    });
  });
}
