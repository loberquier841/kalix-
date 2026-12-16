import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/models/category.dart';
import 'package:kalix/models/period_budget.dart';
import 'package:kalix/models/transaction.dart' as model;
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/memory_key_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('une base v17 avec des données passe en v24 sans rien perdre', () async {
    SharedPreferences.setMockInitialValues({});
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('kalix_v17_v19_');
    addTearDown(() async {
      await DatabaseService.resetAndDeleteTestDatabase();
      DatabaseService.testDatabasePath = null;
      await dir.delete(recursive: true);
    });

    final seedPath = p.join(dir.path, 'seed.db');
    DatabaseService.testDatabasePath = seedPath;
    await DatabaseService.instance.insertTransaction(model.Transaction(
      id: 'ancienne',
      amount: 42,
      category: 'Courses',
      description: 'avant migration',
      date: DateTime(2026, 2, 10),
      type: model.TransactionType.expense,
    ));
    final now = DateTime.utc(2026, 2, 10);
    await DatabaseService.instance.insertCategory(Category(
        id: 'ancienne-cat', name: 'Courses', userId: 'primary', createdAt: now, updatedAt: now));

    // Ramène le schéma à la v17 (sans `tags` ni `parent_id`), sur une copie.
    final db = await DatabaseService.instance.database;
    await db.execute('ALTER TABLE transactions DROP COLUMN tags');
    await db.execute('ALTER TABLE categories DROP COLUMN parent_id');
    await db.execute('ALTER TABLE accounts DROP COLUMN term_details');
    await db.execute('ALTER TABLE transactions DROP COLUMN refund_of');
    await db.execute('DROP TABLE period_budgets');
    await db.execute('ALTER TABLE transactions DROP COLUMN updated_at');
    await db.execute('PRAGMA user_version = 17');
    final oldPath = p.join(dir.path, 'v17.db');
    await db.execute("VACUUM INTO '$oldPath'");
    await DatabaseService.resetAndDeleteTestDatabase();

    DatabaseService.testDatabasePath = oldPath;
    final migrated = await DatabaseService.instance.database;
    expect(await migrated.getVersion(), 24);

    final tx = (await DatabaseService.instance.getTransactions()).single;
    expect(tx.description, 'avant migration');
    expect(tx.amount, 42);
    expect(tx.tags, isEmpty);

    await DatabaseService.instance.insertAccount(Account(
        id: 'terme', name: 'CAT', type: AccountType.termDeposit,
        createdAt: now, updatedAt: now,
        maturityDate: DateTime(2028, 6, 30), interestRateBps: 325));
    final account = await DatabaseService.instance.getAccount('terme');
    expect(account?.maturityDate, DateTime(2028, 6, 30));
    expect(account?.interestRateBps, 325);

    await DatabaseService.instance
        .setPeriodBudget('Courses', BudgetPeriod.weekly, 8000);
    expect((await DatabaseService.instance.getPeriodBudgets()).single.amountCents, 8000);

    final category = await DatabaseService.instance.getCategoryById('ancienne-cat');
    expect(category?.name, 'Courses');
    expect(category?.parentId, isNull);
  });

  test('une base v23 garde ses plafonds en passant en v24', () async {
    SharedPreferences.setMockInitialValues({});
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('kalix_v23_v24_');
    addTearDown(() async {
      await DatabaseService.resetAndDeleteTestDatabase();
      DatabaseService.testDatabasePath = null;
      await dir.delete(recursive: true);
    });

    DatabaseService.testDatabasePath = p.join(dir.path, 'seed.db');
    await DatabaseService.instance
        .setPeriodBudget('Loisirs', BudgetPeriod.yearly, 120000);
    final db = await DatabaseService.instance.database;
    await db.execute('ALTER TABLE period_budgets DROP COLUMN is_deleted');
    await db.execute('ALTER TABLE period_budgets DROP COLUMN updated_at');
    await db.execute('PRAGMA user_version = 23');
    final oldPath = p.join(dir.path, 'v23.db');
    await db.execute("VACUUM INTO '$oldPath'");
    await DatabaseService.resetAndDeleteTestDatabase();

    DatabaseService.testDatabasePath = oldPath;
    final kept = await DatabaseService.instance.getPeriodBudgets();
    expect(kept.single.category, 'Loisirs');
    expect(kept.single.amountCents, 120000);
  });

}
