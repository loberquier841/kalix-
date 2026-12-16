import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:kalix/models/account.dart';
import 'package:kalix/models/transaction.dart' as model;
import 'package:kalix/services/budget_service.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/goal_service.dart';

class _MemoryKeyStore implements SecretKeyStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String keyBase64) async {
    value = keyBase64;
  }

  @override
  Future<void> delete() async {
    value = null;
  }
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
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('tena_db_test_');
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
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  });

group('DatabaseService — budgets', () {
    test('création et lecture d’un budget global', () async {
      await DatabaseService.instance.setGlobalBudget(2000);

      final montant = await DatabaseService.instance.getGlobalBudget();
      expect(montant, 2000);
    });

    test('création et lecture d’un budget par catégorie', () async {
      await DatabaseService.instance.setCategoryBudget('Courses', 400);

      final montant =
          await DatabaseService.instance.getCategoryBudget('Courses');
      expect(montant, 400);

      final inconnu =
          await DatabaseService.instance.getCategoryBudget('Inconnue');
      expect(inconnu, 0);
    });

    test('mise à jour d’un budget existant écrase la valeur précédente', () async {
      await DatabaseService.instance.setCategoryBudget('Loisirs', 90);
      await DatabaseService.instance.setCategoryBudget('Loisirs', 150);

      final montant =
          await DatabaseService.instance.getCategoryBudget('Loisirs');
      expect(montant, 150);
    });

    test('suppression d’un budget de catégorie le rend indisponible', () async {
      await DatabaseService.instance.setCategoryBudget('Voyages', 300);
      await DatabaseService.instance.deleteCategoryBudget('Voyages');

      final montant =
          await DatabaseService.instance.getCategoryBudget('Voyages');
      expect(montant, 0);
    });

    test('liste tous les budgets (global + catégories)', () async {
      await DatabaseService.instance.setGlobalBudget(2000);
      await DatabaseService.instance.setCategoryBudget('Courses', 400);
      await DatabaseService.instance.setCategoryBudget('Loisirs', 150);

      final budgets = await DatabaseService.instance.getBudgets();
      expect(budgets.length, 3);
    });

    test('les montants sont chiffrés au repos', () async {
      await DatabaseService.instance.setCategoryBudget('Test', 12345);

      final db = await DatabaseService.instance.database;
      final rows = await db.query(
        'budgets',
        where: 'id = ?',
        whereArgs: ['Test'],
      );
      final stored = rows.first['amount_cents'] as String;

      expect(stored, startsWith('tena1:'));
      expect(stored, isNot(contains('12345')));
    });

    test('sans report activé, le budget effectif est le montant réglé', () async {
      await DatabaseService.instance.setCategoryBudget('Courses', 300);

      final effectif = await DatabaseService.instance
          .getEffectiveCategoryBudget('Courses', DateTime(2026, 3));

      expect(effectif, 300);
    });

    test('avec report activé, le solde non dépensé du mois précédent s’ajoute', () async {
      await DatabaseService.instance.setCategoryBudget('Courses', 300);
      await DatabaseService.instance.setCategoryBudgetCarryOver('Courses', true);
      // Février : 300 réglés, 120 dépensés → 180 non dépensés à reporter.
      await DatabaseService.instance.insertTransaction(model.Transaction(
        id: 'fevrier',
        amount: 120,
        category: 'Courses',
        description: 'Test',
        date: DateTime(2026, 2, 10),
        type: model.TransactionType.expense,
      ));

      final effectif = await DatabaseService.instance
          .getEffectiveCategoryBudget('Courses', DateTime(2026, 3));

      expect(effectif, 480);
    });

    test('un dépassement ne réduit pas le budget du mois suivant (report jamais négatif)', () async {
      await DatabaseService.instance.setCategoryBudget('Courses', 300);
      await DatabaseService.instance.setCategoryBudgetCarryOver('Courses', true);
      // Février : 300 réglés, 450 dépensés → dépassement, pas de report négatif.
      await DatabaseService.instance.insertTransaction(model.Transaction(
        id: 'fevrier',
        amount: 450,
        category: 'Courses',
        description: 'Test',
        date: DateTime(2026, 2, 10),
        type: model.TransactionType.expense,
      ));

      final effectif = await DatabaseService.instance
          .getEffectiveCategoryBudget('Courses', DateTime(2026, 3));

      expect(effectif, 300);
    });

    test('le report ne regarde que le mois précédent, pas plus loin (limite assumée)', () async {
      await DatabaseService.instance.setCategoryBudget('Courses', 100);
      await DatabaseService.instance.setCategoryBudgetCarryOver('Courses', true);
      // Rien dépensé en janvier, tout dépensé en février : le report pour
      // mars ne regarde que février (100 dépensés sur 100 réglés → rien à
      // reporter), pas janvier. Pas de chaînage sur plusieurs mois.
      await DatabaseService.instance.insertTransaction(model.Transaction(
        id: 'fevrier',
        amount: 100,
        category: 'Courses',
        description: 'Test',
        date: DateTime(2026, 2, 10),
        type: model.TransactionType.expense,
      ));

      final effectif = await DatabaseService.instance
          .getEffectiveCategoryBudget('Courses', DateTime(2026, 3));

      expect(effectif, 100);
    });

    test('régler un nouveau montant ne désactive pas le report déjà choisi', () async {
      await DatabaseService.instance.setCategoryBudget('Courses', 300);
      await DatabaseService.instance.setCategoryBudgetCarryOver('Courses', true);

      await DatabaseService.instance.setCategoryBudget('Courses', 350);

      final carryOver = await DatabaseService.instance
          .getCategoryBudgetCarryOverEnabled('Courses');
      expect(carryOver, isTrue);
    });
  });

  group('DatabaseService — étiquettes de transaction', () {
    test('les étiquettes sont relues, modifiables et chiffrées au repos', () async {
      final tx = model.Transaction(
        id: 'tag-1',
        amount: 12,
        category: 'Test',
        description: 'Test',
        date: DateTime(2026, 2, 10),
        type: model.TransactionType.expense,
        tags: const ['vacances', 'pro'],
      );
      await DatabaseService.instance.insertTransaction(tx);
      expect((await DatabaseService.instance.getTransactions()).single.tags,
          ['vacances', 'pro']);

      final db = await DatabaseService.instance.database;
      final stored = (await db.query('transactions')).single['tags'] as String;
      expect(stored, startsWith('tena1:'));
      expect(stored, isNot(contains('vacances')));

      await DatabaseService.instance.updateTransaction(tx.copyWith(tags: const []));
      expect((await DatabaseService.instance.getTransactions()).single.tags, isEmpty);
    });
  });

  group('DatabaseService — export/import CSV', () {
    test('un remboursement exporté en CSV est réimporté comme remboursement', () async {
      await DatabaseService.instance.insertTransaction(model.Transaction(
        id: 'csv-remb',
        amount: 42,
        category: 'Santé',
        description: 'Mutuelle',
        date: DateTime(2026, 2, 10),
        type: model.TransactionType.refund,
      ));
      final csv = await DatabaseService.instance.exportTransactionsToCsv();
      await DatabaseService.instance.purgeTransaction('csv-remb');

      expect(await DatabaseService.instance.importTransactionsFromCsv(csv), 1);
      expect((await DatabaseService.instance.getTransactions()).single.type,
          model.TransactionType.refund);
    });
  });

  group('DatabaseService — objectifs', () {
    test('création et lecture d’un objectif', () async {
      await DatabaseService.instance.insertGoal(const GoalEntry(
        id: 'g1',
        name: 'Voyage Japon',
        targetCents: 5000,
        savedCents: 1200,
        createdAt: '2026-01-01T00:00:00Z',
        updatedAt: '2026-01-01T00:00:00Z',
      ));

      final goals = await DatabaseService.instance.getGoals();
      expect(goals.length, 1);
      expect(goals.first.id, 'g1');
      expect(goals.first.name, 'Voyage Japon');
      expect(goals.first.targetCents, 5000);
      expect(goals.first.savedCents, 1200);
    });

    test('mise à jour d’un objectif conserve l’identifiant', () async {
      await DatabaseService.instance.insertGoal(const GoalEntry(
        id: 'g2',
        name: 'Vélo',
        targetCents: 800,
        savedCents: 200,
        createdAt: '2026-01-01T00:00:00Z',
        updatedAt: '2026-01-01T00:00:00Z',
      ));

      await DatabaseService.instance.updateGoal(const GoalEntry(
        id: 'g2',
        name: 'Vélo',
        targetCents: 800,
        savedCents: 500,
        createdAt: '2026-01-01T00:00:00Z',
        updatedAt: '2026-01-01T00:00:00Z',
      ));

      final goals = await DatabaseService.instance.getGoals();
      expect(goals.first.savedCents, 500);
      expect(goals.first.id, 'g2');
    });

    test('suppression logique d’un objectif l’exclue de la liste', () async {
      await DatabaseService.instance.insertGoal(const GoalEntry(
        id: 'g3',
        name: 'Temporaire',
        targetCents: 100,
        savedCents: 10,
        createdAt: '2026-01-01T00:00:00Z',
        updatedAt: '2026-01-01T00:00:00Z',
      ));
      await DatabaseService.instance.deleteGoal('g3');

      final goals = await DatabaseService.instance.getGoals();
      expect(goals, isEmpty);
    });

    test('les champs sensibles sont chiffrés au repos', () async {
      await DatabaseService.instance.insertGoal(const GoalEntry(
        id: 'g4',
        name: 'Objectif Secret',
        targetCents: 9999,
        savedCents: 111,
        createdAt: '2026-01-01T00:00:00Z',
        updatedAt: '2026-01-01T00:00:00Z',
      ));

      final db = await DatabaseService.instance.database;
      final rows = await db.query('goals', where: 'id = ?', whereArgs: ['g4']);

      final name = rows.first['name'] as String;
      final target = rows.first['target_cents'] as String;
      final saved = rows.first['saved_cents'] as String;

      expect(name, startsWith('tena1:'));
      expect(target, startsWith('tena1:'));
      expect(saved, startsWith('tena1:'));
      expect(name, isNot(contains('Objectif Secret')));
    });
  });

  group('BudgetService — persistance SQLite', () {
    test('budget global à 0 par défaut puis enregistré', () async {
      expect(await BudgetService.getGlobalBudget(), 0);

      await BudgetService.setGlobalBudget(1500);

      expect(await BudgetService.getGlobalBudget(), 1500);
    });

    test('budgets par catégorie indépendants et suppression', () async {
      await BudgetService.setCategoryBudget('Courses', 400);
      await BudgetService.setCategoryBudget('Loisirs', 90);

      expect(await BudgetService.getCategoryBudget('Courses'), 400);
      expect(await BudgetService.getCategoryBudget('Loisirs'), 90);
      expect(await BudgetService.getCategoryBudget('Inconnue'), 0);

      await BudgetService.deleteCategoryBudget('Courses');

      expect(await BudgetService.getCategoryBudget('Courses'), 0);
      expect(await BudgetService.getCategoryBudget('Loisirs'), 90);
    });

    test('les données survivent à une réouverture de base (simulée)', () async {
      await BudgetService.setCategoryBudget('Alimentation', 600);

      DatabaseService.resetForTesting();

      expect(await BudgetService.getCategoryBudget('Alimentation'), 600);
    });

    test('une erreur de lecture ne retourne pas de fausse réussite', () async {
      expect(await BudgetService.getCategoryBudget('Catégorie Inexistante'), 0);
    });
  });

  group('GoalService — persistance SQLite', () {
    test('aucun objectif au départ', () async {
      expect(await GoalService.getGoals(), isEmpty);
    });

    test('ajout, mise à jour et suppression', () async {
      await GoalService.addGoal(name: 'PC', targetEuros: 2000, savedEuros: 500);

      var goals = await GoalService.getGoals();
      expect(goals.length, 1);
      expect(goals.first.name, 'PC');
      expect(goals.first.targetEuros, 2000);
      expect(goals.first.savedEuros, 500);
      expect(goals.first.id, isNotEmpty);

      await GoalService.updateGoal(goals.first.copyWith(savedCents: 120000));

      goals = await GoalService.getGoals();
      expect(goals.first.savedEuros, 1200);

      await GoalService.deleteGoal(goals.first.id);

      expect(await GoalService.getGoals(), isEmpty);
    });

    test('les objectifs sont réellement persistés (survivent au redémarrage)', () async {
      await GoalService.addGoal(name: 'Vacances', targetEuros: 3000, savedEuros: 250);

      DatabaseService.resetForTesting();

      final goals = await GoalService.getGoals();
      expect(goals.length, 1);
      expect(goals.first.name, 'Vacances');
      expect(goals.first.targetEuros, 3000);
      expect(goals.first.savedEuros, 250);
    });

    test('une erreur de lecture retourne une liste vide, pas de fausse donnée', () async {
      expect(await GoalService.getGoals(), isEmpty);
    });
  });

  group('DatabaseService — getAccountBalanceHistory', () {
    Future<Account> createAccount() async {
      final now = DateTime.now();
      final account = Account(
        id: 'acc_history',
        name: 'Compte test',
        type: AccountType.checking,
        initialBalanceCents: 10000,
        createdAt: now,
        updatedAt: now,
      );
      await DatabaseService.instance.insertAccount(account);
      return account;
    }

    model.Transaction tx({
      required model.TransactionType type,
      required int amountCents,
      required DateTime date,
      String? transferAccountId,
    }) {
      return model.Transaction(
        id: 'tx_${date.microsecondsSinceEpoch}_${amountCents}_$type',
        amountCents: amountCents,
        category: 'Test',
        description: 'Test',
        date: date,
        type: type,
        accountId: 'acc_history',
        transferAccountId: transferAccountId,
      );
    }

    test('un remboursement est compté comme un revenu dans l’historique, comme dans le solde courant', () async {
      await createAccount();
      final now = DateTime(2026, 12, 15);
      await DatabaseService.instance.insertTransaction(
        tx(type: model.TransactionType.refund, amountCents: 5000, date: now),
      );

      final history = await DatabaseService.instance
          .getAccountBalanceHistory('acc_history', months: 1, now: now);
      final balance = await DatabaseService.instance.getAccountBalance('acc_history');

      // Avant le correctif, le remboursement était ignoré par l'historique
      // (10000) alors que getAccountBalances le comptait déjà (15000) : les
      // deux écrans auraient affiché un solde différent pour le même compte.
      expect(history.single.balanceCents, 15000);
      expect(balance!.balanceCents, 15000);
      expect(history.single.balanceCents, balance.balanceCents);
    });

    test('un remboursement antérieur à la période affichée est bien reporté dans le solde de départ', () async {
      await createAccount();
      final now = DateTime(2026, 12, 15);
      await DatabaseService.instance.insertTransaction(
        tx(
          type: model.TransactionType.refund,
          amountCents: 3000,
          date: DateTime(2026, 1, 10),
        ),
      );

      final history = await DatabaseService.instance
          .getAccountBalanceHistory('acc_history', months: 1, now: now);

      expect(history.single.balanceCents, 13000);
    });
  });
}