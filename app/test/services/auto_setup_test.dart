import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/auto_setup.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    CryptoService.debugSetKey(null);
    CryptoService.useKeyStore(MemoryKeyStore());
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    dir = await Directory.systemTemp.createTemp('kalix_auto_setup');
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = p.join(dir.path, 'a.db');
  });

  tearDown(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = null;
    await dir.delete(recursive: true);
  });

  Future<void> spend(String id, int cents, DateTime date) =>
      DatabaseService.instance.insertTransaction(Transaction(
          id: id,
          amountCents: cents,
          category: 'Courses',
          description: id,
          date: date,
          type: TransactionType.expense));

  test('budgets créés une fois, à partir de deux mois réels', () async {
    final now = DateTime(2026, 12, 27);
    await spend('a', 20100, DateTime(2026, 11, 3));
    expect(await AutoSetup.budgets(userId: 'primary', now: now), 0);
    await spend('b', 30000, DateTime(2026, 10, 3));
    expect(await AutoSetup.budgets(userId: 'primary', now: now), 1);
    final budget = (await DatabaseService.instance.getBudgets()).single;
    expect(budget.amountCents, 26000);
    expect(await AutoSetup.budgets(userId: 'primary', now: now), 0);
  });

  test('résumé du mois écoulé, une seule fois', () async {
    final now = DateTime(2026, 12, 1);
    expect(await AutoSetup.recap(userId: 'primary', now: now), isNull);
    await spend('a', 4250, DateTime(2026, 11, 3));
    final report = await AutoSetup.recap(userId: 'primary', now: now);
    expect(report!.expenses, 42.5);
    expect(report.topCategories.single.category, 'Courses');
    expect(await AutoSetup.recap(userId: 'primary', now: now), isNull);
  });
}
