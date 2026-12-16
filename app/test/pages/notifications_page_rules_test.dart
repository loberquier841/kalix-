import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/models/transaction.dart' as model;
import 'package:kalix/pages/notifications_page.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/memory_key_store.dart';

/// `NotificationRules.checkNegativeBalance` (catalogue KALIX-F04251–04300)
/// et `checkGoals` existaient depuis toujours mais n'étaient appelées nulle
/// part dans l'app (seulement dans leurs propres tests unitaires) : aucune
/// alerte de solde négatif ni d'objectif atteint n'apparaissait jamais dans
/// `NotificationsPage`, qui ne calculait que les dépassements de budget.
/// Corrigé le 2026-12-14 : vérifie que les deux alertes apparaissent
/// désormais réellement à l'écran.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = Directory.systemTemp.createTempSync('kalix_notif_rules_');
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

  testWidgets(
      'affiche une alerte de solde négatif quand les dépenses du mois dépassent les revenus',
      (tester) async {
    await tester.runAsync(() async {
      final account = await AccountService.create(
        name: 'Compte courant',
        type: AccountType.checking,
        initialBalanceCents: 0,
      );
      final db = DatabaseService.instance;
      final now = DateTime.now();
      await db.insertTransaction(
        model.Transaction(
          id: 'tx_income',
          amountCents: 150000,
          category: 'Salaire',
          description: 'Salaire',
          date: DateTime(now.year, now.month, 1),
          type: model.TransactionType.income,
          accountId: account.id,
        ),
        userId: AppScope.activeUserId,
      );
      await db.insertTransaction(
        model.Transaction(
          id: 'tx_expense',
          amountCents: -200000,
          category: 'Loyer',
          description: 'Loyer',
          date: DateTime(now.year, now.month, 2),
          type: model.TransactionType.expense,
          accountId: account.id,
        ),
        userId: AppScope.activeUserId,
      );
      await tester.pumpWidget(const MaterialApp(home: NotificationsPage()));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Solde négatif ce mois-ci'), findsOneWidget);
  });

  testWidgets(
      'aucune alerte de dépassement quand le report couvre la dépense du mois',
      (tester) async {
    await tester.runAsync(() async {
      final db = DatabaseService.instance;
      final userId = AppScope.activeUserId;
      final now = DateTime.now();
      await db.setCategoryBudget('Courses', 300, userId: userId);
      await db.setCategoryBudgetCarryOver('Courses', true, userId: userId);
      // Rien dépensé le mois dernier : 600 disponibles ce mois-ci.
      await db.insertTransaction(
        model.Transaction(
          id: 'tx_courses',
          amountCents: 45000,
          category: 'Courses',
          description: 'Courses',
          date: DateTime(now.year, now.month, 1),
          type: model.TransactionType.expense,
        ),
        userId: userId,
      );
      await tester.pumpWidget(const MaterialApp(home: NotificationsPage()));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 600));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('Budget dépassé'), findsNothing);
  });

  testWidgets('affiche une alerte quand un objectif d’épargne est atteint',
      (tester) async {
    await tester.runAsync(() async {
      final db = DatabaseService.instance;
      final now = DateTime.now().toUtc().toIso8601String();
      await db.insertGoal(
        GoalEntry(
          id: 'goal_1',
          name: 'Vacances',
          targetCents: 100000,
          savedCents: 100000,
          createdAt: now,
          updatedAt: now,
        ),
        userId: AppScope.activeUserId,
      );
      await tester.pumpWidget(const MaterialApp(home: NotificationsPage()));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Objectif atteint : Vacances'), findsOneWidget);
  });
}
