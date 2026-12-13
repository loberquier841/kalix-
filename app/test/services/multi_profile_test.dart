import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/pages/profile_page.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/budget_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = Directory.systemTemp.createTempSync('kalix_multi_profile_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );
    DatabaseService.testDatabasePath = p.join(tempDir.path, 'test.db');
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppScope.resetForTest();
    await AppScope.init();
    await DatabaseService.resetAndDeleteTestDatabase();
  });

  test('isolation stricte entre deux profils locaux (comptes, transactions, budgets)', () async {
    final p1 = await AppScope.createProfile('Personnel');
    final p2 = await AppScope.createProfile('Pro');

    await AppScope.switchProfile(p1.id);
    expect(AppScope.activeUserId, p1.id);

    final db = DatabaseService.instance;
    await db.insertAccount(
      Account(
        id: 'acc_p1_${DateTime.now().microsecondsSinceEpoch}',
        name: 'Compte Perso',
        type: AccountType.checking,
        initialBalanceCents: 100000,
        currency: 'EUR',
        createdAt: DateTime(2026, 12, 13),
        updatedAt: DateTime(2026, 12, 13),
      ),
      userId: AppScope.activeUserId,
    );
    await db.insertTransaction(
      Transaction(
        id: 'tx_p1_${DateTime.now().microsecondsSinceEpoch}',
        description: 'Courses Perso',
        amountCents: 4500,
        type: TransactionType.expense,
        category: 'Alimentation',
        date: DateTime(2026, 12, 13),
      ),
      userId: AppScope.activeUserId,
    );
    await BudgetService.setGlobalBudget(50000, userId: AppScope.activeUserId);

    // Bascule sur le profil 2 : aucune donnée du profil 1 ne doit fuir.
    await AppScope.switchProfile(p2.id);
    expect(AppScope.activeUserId, p2.id);

    final accsP2 = await db.getAccounts(userId: AppScope.activeUserId);
    final txsP2 = await db.getTransactions(userId: AppScope.activeUserId);
    final budgetP2 = await BudgetService.getGlobalBudget(userId: AppScope.activeUserId);

    expect(accsP2.where((a) => a.name == 'Compte Perso'), isEmpty);
    expect(txsP2.where((t) => t.description == 'Courses Perso'), isEmpty);
    expect(budgetP2, isNot(50000));

    // Retour sur le profil 1 : ses données sont intactes.
    await AppScope.switchProfile(p1.id);
    final accsP1 = await db.getAccounts(userId: AppScope.activeUserId);
    final txsP1 = await db.getTransactions(userId: AppScope.activeUserId);
    final budgetP1 = await BudgetService.getGlobalBudget(userId: AppScope.activeUserId);

    expect(accsP1.any((a) => a.name == 'Compte Perso'), isTrue);
    expect(txsP1.any((t) => t.description == 'Courses Perso'), isTrue);
    expect(budgetP1, 50000);
  });

  testWidgets('ProfilePage permet de créer un deuxième profil et de basculer', (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const MaterialApp(home: ProfilePage()));
      await Future.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.scrollUntilVisible(
      find.text('Profils locaux'),
      300,
      scrollable: find.byType(Scrollable),
    );
    await tester.pump();

    expect(find.text('Profils locaux'), findsOneWidget);
    expect(find.text('Profil principal'), findsOneWidget);

    await tester.tap(find.text('Nouveau profil'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.enterText(find.byType(TextField), 'Secondaire');
    await tester.tap(find.text('Créer'));
    await tester.runAsync(() async {
      await Future.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Secondaire'), findsOneWidget);
    expect(AppScope.activeUserId, isNot(AppScope.defaultUserId));

    await tester.tap(find.text('Profil principal'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(AppScope.activeUserId, AppScope.defaultUserId);
  });
}
