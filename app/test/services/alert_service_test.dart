import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/period_budget.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/alert_service.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/notification_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

void main() {
  late Directory dir;
  final db = DatabaseService.instance;
  final now = DateTime(2026, 12, 16);

  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    AppScope.resetForTest();
    await AppScope.init();
    useMemoryKeyStore();
    dir = await Directory.systemTemp.createTemp('kalix_alerts_');
    DatabaseService.testDatabasePath = p.join(dir.path, 'test.db');
    await DatabaseService.resetAndDeleteTestDatabase();
    await db.setPeriodBudget('Loisirs', BudgetPeriod.weekly, 5000);
    await db.insertTransaction(Transaction(
      id: 'cine',
      amountCents: 6000,
      category: 'Loisirs',
      description: 'Cinéma',
      date: now,
      type: TransactionType.expense,
    ));
  });
  tearDown(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = null;
    await dir.delete(recursive: true);
  });

  test('un plafond dépassé crée une alerte sans ouvrir la page', () async {
    final alerts = await AlertService.evaluate(userId: 'primary', at: now);
    expect(alerts.where((a) => a.id.startsWith('plafond_depasse')), hasLength(1));
    final stored = await NotificationService.getNotifications(userId: 'primary');
    expect(stored.where((a) => a.id.startsWith('plafond_depasse')), hasLength(1));
  });

  test('une catégorie d’alertes coupée ne produit rien', () async {
    await NotificationService.setKindEnabled(NotificationKind.budgets, false,
        userId: 'primary');
    final alerts = await AlertService.evaluate(userId: 'primary', at: now);
    expect(alerts.where((a) => a.id.startsWith('plafond_')), isEmpty);
  });

  test('« Tout effacer » ne fait pas revenir les mêmes alertes', () async {
    await AlertService.evaluate(userId: 'primary', at: now);
    await NotificationService.markAllRead(userId: 'primary');
    await AlertService.evaluate(userId: 'primary', at: now);
    expect(await NotificationService.getNotifications(userId: 'primary'), isEmpty);
  });

  test('une alerte d’une nouvelle semaine revient après un effacement', () async {
    await AlertService.evaluate(userId: 'primary', at: now);
    await NotificationService.markAllRead(userId: 'primary');
    final next = now.add(const Duration(days: 7));
    await db.insertTransaction(Transaction(
      id: 'concert',
      amountCents: 7000,
      category: 'Loisirs',
      description: 'Concert',
      date: next,
      type: TransactionType.expense,
    ));
    await AlertService.evaluate(userId: 'primary', at: next);
    final stored = await NotificationService.getNotifications(userId: 'primary');
    expect(stored.where((a) => a.id.startsWith('plafond_depasse')), hasLength(1));
  });

}
