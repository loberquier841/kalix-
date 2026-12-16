import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/pages/budget_page.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/budget_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

void main() {
  testWidgets('les budgets proposés ne sont créés qu’après validation, sans écraser',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    useMemoryKeyStore();
    SharedPreferences.setMockInitialValues({});
    AppScope.resetForTest();
    final dir = Directory.systemTemp.createTempSync('kalix_budget_auto_');
    addTearDown(() => dir.deleteSync(recursive: true));
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dir.path,
    );
    DatabaseService.testDatabasePath = p.join(dir.path, 'test.db');

    final now = DateTime.now();
    late String userId;
    await tester.runAsync(() async {
      await AppScope.init();
      userId = AppScope.activeUserId;
      await DatabaseService.resetAndDeleteTestDatabase();
      var i = 0;
      for (final (category, cents) in [('Alimentation', 31200), ('Transport', 9500)]) {
        await DatabaseService.instance.insertTransaction(
          Transaction(
            id: 'auto-${i++}',
            amountCents: cents,
            category: category,
            description: category,
            date: DateTime(now.year, now.month - 1, 10),
            type: TransactionType.expense,
          ),
          userId: userId,
        );
      }
      await BudgetService.setCategoryBudget('Transport', 42, userId: userId);
    });

    Future<void> settle() async {
      for (var i = 0; i < 150; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.pumpWidget(MaterialApp(
      home: BudgetPage(month: DateTime(now.year, now.month)),
    ));
    final button = find.text('Créer mes budgets automatiquement');
    for (var i = 0; i < 400 && button.evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    await tester.tap(button);
    final dialog = find.text('Créer ces budgets');
    for (var i = 0; i < 400 && dialog.evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('320 € par mois'), findsOneWidget);
    expect(find.text('100 € par mois'), findsNothing);
    late double before;
    await tester.runAsync(() async {
      before = await BudgetService.getCategoryBudget('Alimentation', userId: userId);
    });
    expect(before, 0);

    await tester.tap(find.text('Créer ces budgets'));
    await settle();

    await tester.runAsync(() async {
      expect(await BudgetService.getCategoryBudget('Alimentation', userId: userId), 320);
      expect(await BudgetService.getCategoryBudget('Transport', userId: userId), 42);
      await DatabaseService.resetAndDeleteTestDatabase();
    });
    DatabaseService.testDatabasePath = null;
  });
}
