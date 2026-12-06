import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import 'package:kalix/models/account.dart';
import 'package:kalix/models/category.dart';
import 'package:kalix/models/recurring_transaction.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/backup_service.dart';
import 'package:kalix/services/category_repository.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/recurring_rule_service.dart';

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

  late Directory tempDir;
  late String dbPath;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('tena_v13_');
    dbPath = p.join(tempDir.path, 'v13.db');
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = dbPath;
    CategoryRepository.resetSeedCache();
    CryptoService.debugSetKey(null);
    CryptoService.useKeyStore(_MemoryKeyStore());
  });

  tearDown(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = null;
    CategoryRepository.resetSeedCache();
    if (tempDir.existsSync()) {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  });

  group('migration v13', () {
    test('une base v12 gagne les tables catégories et récurrences', () async {
      final legacy = await databaseFactoryFfi.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 12,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE transactions (
                id TEXT PRIMARY KEY,
                amount REAL NOT NULL,
                amount_cents TEXT,
                category TEXT NOT NULL,
                description TEXT NOT NULL,
                date TEXT NOT NULL,
                type TEXT NOT NULL,
                notes TEXT NOT NULL DEFAULT '',
                is_deleted INTEGER NOT NULL DEFAULT 0,
                userId TEXT NOT NULL DEFAULT 'primary',
                account_id TEXT NOT NULL DEFAULT 'default',
                transfer_account_id TEXT,
                is_reconciled INTEGER NOT NULL DEFAULT 0
              )
            ''');
          },
        ),
      );
      await legacy.close();

      final db = await DatabaseService.instance.database;
      final tables = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table'");
      final names = tables.map((row) => row['name']).toSet();
      expect(names, contains('categories'));
      expect(names, contains('recurring_transactions'));
      expect(await db.getVersion(), 15);

      final indexes = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='index'");
      final indexNames = indexes.map((row) => row['name']).toSet();
      expect(indexNames, contains('idx_categories_user'));
      expect(indexNames, contains('idx_recurring_next_gen'));
    });

    test('les catégories par défaut sont amorcées et chiffrées au repos',
        () async {
      final categories = await CategoryRepository.instance.getCategories();
      expect(categories.length, greaterThanOrEqualTo(12));
      expect(categories.map((c) => c.name), contains('Alimentation'));
      expect(categories.where((c) => c.isSystem), isNotEmpty);

      final db = await DatabaseService.instance.database;
      final rows = await db.query('categories');
      expect(rows, isNotEmpty);
      // Le nom n'est jamais stocké en clair.
      expect(rows.any((row) => '${row['name']}'.startsWith('tena1:')), isTrue);
      expect(rows.any((row) => row['name'] == 'Alimentation'), isFalse);
    });
  });

  group('catégories enrichies', () {
    test('CRUD + règles de validation persistées', () async {
      final created = await CategoryRepository.instance.add(
        'Restaurants',
        colorHex: '#FF0000',
        iconCodePoint: 0xe56c,
        validationRules: const CategoryValidationRules(
          minAmountCents: 500,
          maxAmountCents: 20000,
          requiredNote: true,
          allowedTypes: [TransactionType.expense],
        ),
      );

      final fetched = await CategoryRepository.instance.getCategory(created.id);
      expect(fetched, isNotNull);
      expect(fetched!.name, 'Restaurants');
      expect(fetched.color, '#FF0000');
      expect(fetched.validationRules!.minAmountCents, 500);
      expect(fetched.validationRules!.maxAmountCents, 20000);
      expect(fetched.validationRules!.requiredNote, isTrue);
      expect(fetched.validationRules!.allowedTypes,
          [TransactionType.expense]);

      final invalid = fetched.validationRules!.validateTransaction(
        amountCents: 100,
        type: TransactionType.income,
        notes: '',
      );
      expect(invalid, isNotNull);

      final valid = fetched.validationRules!.validateTransaction(
        amountCents: 1000,
        type: TransactionType.expense,
        notes: 'déjeuner',
      );
      expect(valid, isNull);

      await CategoryRepository.instance.update(
        fetched.copyWith(name: 'Restos', color: '#00FF00'),
      );
      final renamed = await CategoryRepository.instance.getCategory(created.id);
      expect(renamed!.name, 'Restos');
      expect(renamed.color, '#00FF00');

      await CategoryRepository.instance.delete(created.id);
      expect(await CategoryRepository.instance.getCategory(created.id),
          isNotNull); // toujours en base (soft delete)
      final visible = await CategoryRepository.instance.getCategories();
      expect(visible.any((c) => c.id == created.id), isFalse);
    });

    test('findByName est insensible à la casse', () async {
      await CategoryRepository.instance.getCategories();
      final found =
          await CategoryRepository.instance.findByName('alimentation');
      expect(found, isNotNull);
      expect(found!.name, 'Alimentation');
    });
  });

  group('transactions récurrentes', () {
    test('génère les échéances dues, sans doublon, puis avance la date',
        () async {
      final rule = await RecurringRuleService.instance.add(
        name: 'Loyer',
        amountCents: 85000,
        category: 'Logement',
        type: TransactionType.expense,
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime.utc(2026, 1, 15),
        dayOfMonth: 15,
      );

      final now = DateTime.utc(2026, 3, 20);
      final first = await RecurringRuleService.instance.generateDue(now: now);
      expect(first, 3);

      final transactions =
          await DatabaseService.instance.getTransactions();
      final generated =
          transactions.where((t) => t.id.startsWith('rec_${rule.id}_')).toList();
      expect(generated.length, 3);
      expect(generated.map((t) => t.date.day).toSet(), {15});
      expect(generated.every((t) => t.amountCents == 85000), isTrue);

      final second = await RecurringRuleService.instance.generateDue(now: now);
      expect(second, 0);
      expect(
        (await DatabaseService.instance.getTransactions())
            .where((t) => t.id.startsWith('rec_${rule.id}_'))
            .length,
        3,
      );

      final updated =
          await RecurringRuleService.instance.getRule(rule.id);
      expect(updated!.nextGenerationDate, DateTime.utc(2026, 4, 15));
      expect(updated.lastGeneratedDate, DateTime.utc(2026, 3, 15));
    });

    test('une règle inactive ne génère rien', () async {
      final rule = await RecurringRuleService.instance.add(
        name: 'Abonnement',
        amountCents: 999,
        category: 'Abonnements',
        type: TransactionType.expense,
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime.utc(2026, 1, 1),
        isActive: false,
      );
      final created = await RecurringRuleService.instance.generateDue(
          now: DateTime.utc(2026, 6, 1));
      expect(created, 0);
      expect(
        (await DatabaseService.instance.getTransactions())
            .where((t) => t.id.contains(rule.id)),
        isEmpty,
      );
    });

    test('jour de fin : la génération s’arrête et désactive la règle',
        () async {
      final rule = await RecurringRuleService.instance.add(
        name: 'Temporaire',
        amountCents: 1000,
        category: 'Autres',
        type: TransactionType.expense,
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime.utc(2026, 1, 1),
        endDate: DateTime.utc(2026, 3, 1),
      );
      final created = await RecurringRuleService.instance.generateDue(
          now: DateTime.utc(2026, 6, 1));
      expect(created, 3); // janvier, février, mars
      final updated = await RecurringRuleService.instance.getRule(rule.id);
      expect(updated!.isActive, isFalse);
    });

    test('calcul de la prochaine date mensuelle gère les fins de mois',
        () {
      final rule = RecurringTransaction(
        id: 'r1',
        name: 'Fin de mois',
        amountCents: 100,
        category: 'Autres',
        type: TransactionType.expense,
        frequency: RecurrenceFrequency.monthly,
        dayOfMonth: 31,
        startDate: DateTime.utc(2026, 1, 31),
        nextGenerationDate: DateTime.utc(2026, 1, 31),
        userId: 'primary',
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      );
      final next = rule.calculateNextGenerationDate();
      expect(next.month, 2);
      expect(next.day, 28);
    });
  });

  group('sauvegarde v3', () {
    test('round-trip comptes, catégories enrichies et récurrences', () async {
      final now = DateTime.utc(2026, 1, 1, 12);
      await DatabaseService.instance.insertAccount(
        Account(
          id: 'acc_test',
          name: 'Compte courant',
          type: AccountType.checking,
          currency: 'EUR',
          initialBalanceCents: 123456,
          notes: 'compte principal',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await CategoryRepository.instance.add(
        'Restaurants',
        colorHex: '#FF0000',
        iconCodePoint: 0xe56c,
        validationRules: const CategoryValidationRules(
          minAmountCents: 500,
          requiredNote: true,
          allowedTypes: [TransactionType.expense],
        ),
      );
      await RecurringRuleService.instance.add(
        name: 'Loyer',
        amountCents: 85000,
        category: 'Logement',
        type: TransactionType.expense,
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime.utc(2026, 1, 5),
        dayOfMonth: 5,
      );

      final json = await BackupService.createBackupJson(
        encrypt: false,
        userId: 'primary',
      );

      // Repart d'une base vierge pour prouver que la restauration suffit.
      await DatabaseService.resetAndDeleteTestDatabase();
      DatabaseService.testDatabasePath = dbPath;
      CategoryRepository.resetSeedCache();

      final file = File(p.join(tempDir.path, 'v3_roundtrip.json'));
      await file.writeAsString(json);
      BackupService.testBackupDirectory = tempDir.path;
      addTearDown(() => BackupService.testBackupDirectory = null);

      final result = await BackupService.restoreFromFileDetailed(
        file,
        userId: 'primary',
      );
      expect(result.success, isTrue,
          reason: '${result.errorMessage} / ${result.skipped}');
      expect(result.accountsRestored, greaterThanOrEqualTo(1));
      expect(result.recurringRestored, 1);
      expect(result.categoryDetailsRestored, greaterThanOrEqualTo(1));

      final accounts =
          await DatabaseService.instance.getAccounts(userId: 'primary');
      final restoredAccount =
          accounts.firstWhere((a) => a.id == 'acc_test');
      expect(restoredAccount.name, 'Compte courant');
      expect(restoredAccount.initialBalanceCents, 123456);
      expect(restoredAccount.notes, 'compte principal');

      final categories = await DatabaseService.instance
          .getCategories(userId: 'primary');
      final restaurants = categories.firstWhere((c) => c.name == 'Restaurants');
      expect(restaurants.validationRules, isNotNull);
      expect(restaurants.validationRules!.minAmountCents, 500);
      expect(restaurants.validationRules!.requiredNote, isTrue);

      final rules = await DatabaseService.instance
          .getRecurringTransactions(userId: 'primary');
      final loyer = rules.firstWhere((r) => r.name == 'Loyer');
      expect(loyer.amountCents, 85000);
      expect(loyer.frequency, RecurrenceFrequency.monthly);
      expect(loyer.nextGenerationDate, DateTime.utc(2026, 1, 5));
    });
  });
}
