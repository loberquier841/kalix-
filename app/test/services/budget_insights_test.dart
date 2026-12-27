import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/recurring_transaction.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/budget_insights.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/finance_service.dart';
import 'package:kalix/services/health_service.dart';
import 'package:kalix/services/notification_service.dart';
import 'package:kalix/services/report_service.dart';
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
    dir = await Directory.systemTemp.createTemp('kalix_insights_');
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = p.join(dir.path, 'i.db');
    CryptoService.debugSetKey(null);
    CryptoService.useKeyStore(_MemoryKeyStore());
  });

  tearDown(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = null;
    await dir.delete(recursive: true);
  });

  test('phrase de la situation', () {
    expect(budgetSentence({}, {}), isNull);
    final over = budgetSentence(
        {'Loisirs': 62, 'Courses': 10}, {'Loisirs': 50, 'Courses': 100})!;
    expect(over, contains('Loisirs'));
    expect(over, isNot(contains('Courses')));
    expect(budgetSentence({'Loisirs': 38}, {'Loisirs': 50}),
        contains('tout tient'));
  });

  test('alerte avant dépassement et reste en fin de mois', () {
    final mid = DateTime(2026, 6, 10);
    expect(daysBeforeOverrun(50, 100, mid), 10);
    expect(daysBeforeOverrun(20, 100, mid), isNull);
    expect(
        NotificationRules.checkForecast(
            spentByCategory: {'R': 50},
            budgetByCategory: {'R': 100},
            now: mid),
        hasLength(1));
    expect(
        NotificationRules.checkSurplus(
            globalBudget: 500, expenses: 400, now: mid),
        isEmpty);
    expect(
        NotificationRules.checkSurplus(
            globalBudget: 500, expenses: 400, now: DateTime(2026, 6, 29)),
        hasLength(1));
  });

  test('coût annuel des dépenses régulières', () {
    final r = RecurringTransaction(
      id: 'r',
      name: 'Abonnement',
      userId: 'primary',
      amountCents: 1000,
      category: 'x',
      type: TransactionType.expense,
      frequency: RecurrenceFrequency.monthly,
      startDate: DateTime(2026),
      nextGenerationDate: DateTime(2026),
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    expect(yearlyRecurringCents([r, r.copyWith(isActive: false)]), 12000);
  });

  test('rapports et tableau de bord donnent le même total ; orphelines',
      () async {
    final db = DatabaseService.instance;
    Transaction tx(String id, int cents, TransactionType type,
            {String account = 'default'}) =>
        Transaction(
            id: id,
            amountCents: cents,
            category: 'c',
            description: id,
            date: DateTime(2026, 6, 3),
            type: type,
            accountId: account);
    await db.insertTransaction(tx('a', 5000, TransactionType.income));
    await db.insertTransaction(tx('b', 1200, TransactionType.expense));
    await db.insertTransaction(tx('c', 200, TransactionType.refund));
    await db.insertTransaction(tx('d', 900, TransactionType.transfer));
    final month = DateTime(2026, 6);
    final dashboard = await FinanceService.getSummaryForMonth(month);
    final report = ReportService.build(
        month: month,
        transactions: await db.getTransactions(),
        previousExpenses: 0,
        previousIncome: 0,
        comparedMonths: 0);
    expect(report.expenses, dashboard.expenses);
    expect(report.income, dashboard.income);

    await db.insertTransaction(
        tx('e', 100, TransactionType.expense, account: 'disparu'));
    final health = await HealthService.instance.checkHealth();
    expect(health.issues.join(' '), contains('compte disparu'));
    expect(health.issues.join(' '), contains('transfert'));
    expect(health.allGood, isFalse);
  });
}
