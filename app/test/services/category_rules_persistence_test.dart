import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/transaction_rule_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

/// Catalogue KALIX-F13501–13550 : `TransactionRuleService.learnFromCorrection`
/// existait depuis longtemps mais n'était jamais appelé ni persisté — aucune
/// règle n'était donc réellement apprise avant le 2026-12-14. Vérifie que les
/// règles apprises survivent en base et sont réellement utilisées par
/// `DatabaseService.buildRuleService`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = Directory.systemTemp.createTempSync('kalix_rules_');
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

  Transaction tx(String description, {String category = ''}) => Transaction(
        id: 'tx_${description.hashCode}',
        amount: -12.5,
        category: category,
        description: description,
        date: DateTime(2026, 12, 1),
        type: TransactionType.expense,
      );

  test('une règle apprise persiste et recatégorise une transaction similaire', () async {
    final db = DatabaseService.instance;
    final corrected = tx('Boulangerie Dupont CB', category: 'Boulangerie');
    final rule = TransactionRuleService.learnFromCorrection(corrected, 'Boulangerie');

    await db.insertCategoryRule(rule, userId: AppScope.activeUserId);

    final ruleService = await db.buildRuleService(userId: AppScope.activeUserId);
    final similar = tx('Boulangerie Dupont paiement CB');
    final updated = ruleService.apply(similar);

    expect(updated.category, 'Boulangerie');
  });

  test('supprimer une règle apprise arrête la recatégorisation', () async {
    final db = DatabaseService.instance;
    final corrected = tx('Pressing Martin CB', category: 'Pressing');
    final rule = TransactionRuleService.learnFromCorrection(corrected, 'Pressing');
    await db.insertCategoryRule(rule, userId: AppScope.activeUserId);

    var rules = await db.getCategoryRules(userId: AppScope.activeUserId);
    expect(rules, hasLength(1));

    await db.deleteCategoryRuleByContent(rule.keywords, rule.category,
        userId: AppScope.activeUserId);

    rules = await db.getCategoryRules(userId: AppScope.activeUserId);
    expect(rules, isEmpty);

    final ruleService = await db.buildRuleService(userId: AppScope.activeUserId);
    final similar = tx('Pressing Martin paiement CB');
    final updated = ruleService.apply(similar);
    expect(updated.category, isNot('Pressing'));
  });
}
