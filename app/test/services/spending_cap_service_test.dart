import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/period_budget.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/spending_cap_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

void main() {
  late Directory dir;
  final db = DatabaseService.instance;
  Transaction spend(String id, int cents,
          {TransactionType type = TransactionType.expense}) =>
      Transaction(
        id: id,
        amountCents: cents,
        category: 'Loisirs',
        description: id,
        date: DateTime(2026, 12, 16),
        type: type,
      );
  Future<String?> check(Transaction t) =>
      SpendingCapService.check(t, userId: 'primary');

  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    AppScope.resetForTest();
    await AppScope.init();
    useMemoryKeyStore();
    dir = await Directory.systemTemp.createTemp('kalix_caps_');
    DatabaseService.testDatabasePath = p.join(dir.path, 'test.db');
    await DatabaseService.resetAndDeleteTestDatabase();
    await db.setPeriodBudget('Loisirs', BudgetPeriod.weekly, 5000);
    await db.insertTransaction(spend('cine', 4000));
    await SpendingCapService.setEnabled(true, userId: 'primary');
  });
  tearDown(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = null;
    await dir.delete(recursive: true);
  });

  test('refuse au-delà du plafond, accepte jusqu’au plafond', () async {
    expect(await check(spend('bar', 1001)), contains('10,00 €'));
    expect(await check(spend('bar', 1000)), isNull);
  });

  test('rien n’est bloqué tant que le réglage est coupé', () async {
    await SpendingCapService.setEnabled(false, userId: 'primary');
    expect(await check(spend('bar', 999999)), isNull);
  });

  test('un revenu n’est jamais bloqué', () async {
    expect(await check(spend('don', 999999, type: TransactionType.income)), isNull);
  });

  test('baisser une dépense déjà au-dessus du plafond reste permis', () async {
    await db.insertTransaction(spend('concert', 9000));
    expect(await check(spend('concert', 8000)), isNull);
    expect(await check(spend('concert', 9500)), isNotNull);
  });
}
