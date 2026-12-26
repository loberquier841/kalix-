import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/pages/onboarding_page.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/budget_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/memory_key_store.dart';

void main() {
  final db = DatabaseService.instance;
  late Directory dir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    useMemoryKeyStore();
    dir = Directory.systemTemp.createTempSync('kalix_onboarding_');
    DatabaseService.testDatabasePath = p.join(dir.path, 'test.db');
    await DatabaseService.resetAndDeleteTestDatabase();
  });

  tearDown(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    dir.deleteSync(recursive: true);
  });

  Future<int> balance() async => (await AccountService.getAccount('default',
          userId: 'primary'))!
      .initialBalanceCents;

  test('lecture des montants à la française', () {
    expect(OnboardingSetup.parseCents('1 250,50 €'), 125050);
    expect(OnboardingSetup.parseCents('-42'), -4200);
    expect(OnboardingSetup.parseCents(''), isNull);
    expect(OnboardingSetup.parseCents('abc'), isNull);
  });

  test('solde, salaire et plafond configurent l’app, sans doublon', () async {
    const setup = OnboardingSetup(
        balanceCents: 80000,
        salaryCents: 180000,
        payDay: 5,
        monthlyBudgetCents: 120000);
    final today = DateTime(2026, 12, 16);
    await setup.apply(userId: 'primary', today: today);
    await setup.apply(userId: 'primary', today: today);

    expect(await balance(), 80000);
    expect(await BudgetService.getGlobalBudget(), 1200);
    final salary = (await db.getRecurringTransactions()).single;
    expect(salary.amountCents, 180000);
    expect(salary.nextGenerationDate, DateTime(2027, 1, 5));
  });

  test('tout laissé vide : rien n’est créé', () async {
    await const OnboardingSetup().apply(userId: 'primary');
    expect(await balance(), 0);
    expect(await db.getRecurringTransactions(), isEmpty);
  });

  test('un solde ou un budget déjà en place n’est pas remplacé', () async {
    final account =
        (await AccountService.getAccount('default', userId: 'primary'))!;
    await AccountService.update(account.copyWith(initialBalanceCents: 5000),
        userId: 'primary');
    await BudgetService.setGlobalBudget(900);
    await const OnboardingSetup(balanceCents: 1, monthlyBudgetCents: 100)
        .apply(userId: 'primary');
    expect(await balance(), 5000);
    expect(await BudgetService.getGlobalBudget(), 900);
  });
}
