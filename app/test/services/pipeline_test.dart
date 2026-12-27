import 'package:kalix/services/autopilot_service.dart';
import 'package:kalix/services/transaction_rule_service.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/category.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/category_learning.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/notification_service.dart';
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
    dir = await Directory.systemTemp.createTemp('kalix_pipeline_');
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = p.join(dir.path, 'p.db');
    CryptoService.debugSetKey(null);
    CryptoService.useKeyStore(_MemoryKeyStore());
  });

  tearDown(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = null;
    await dir.delete(recursive: true);
  });

  Transaction tx(String id, int cents, String label,
          {String category = 'Autre', DateTime? date}) =>
      Transaction(
        id: id,
        amountCents: cents,
        category: category,
        description: label,
        date: date ?? DateTime(2026, 6, 1),
        type: TransactionType.expense,
      );

  test('50 opérations proches : aller-retour CSV sans perte ni doublon',
      () async {
    final db = DatabaseService.instance;
    const labels = ['CB CARREFOUR 12', 'PRLV EDF', 'CB PIZZA ROMA', 'VIR Lou'];
    for (var i = 0; i < 50; i++) {
      await db.insertTransaction(Transaction(
        id: 't$i',
        amountCents: 1000 + i % 3,
        category: i.isEven ? 'Alimentation' : 'Logement',
        description: labels[i % 4],
        date: DateTime(2026, 1 + i % 12, 1 + i % 28),
        type: i % 10 == 0 ? TransactionType.transfer : TransactionType.expense,
        accountId: i % 5 == 0 ? 'livret' : 'default',
        transferAccountId: i % 10 == 0 ? 'default' : null,
        tags: i % 7 == 0 ? ['voyage'] : const [],
      ));
    }
    String sig(Transaction t) => '${t.id}|${t.amountCents}|${t.category}|'
        '${t.description}|${t.type.name}|${t.accountId}|'
        '${t.transferAccountId}|${t.tags}';
    final before = (await db.getTransactions()).map(sig).toList()..sort();
    final csv = await db.exportTransactionsToCsv();
    await db.purgeUserData('primary');
    expect(await db.importTransactionsFromCsv(csv), 50);
    await db.importTransactionsFromCsv(csv); // rejouer ne double rien
    final after = (await db.getTransactions()).map(sig).toList()..sort();
    expect(after, before);
  });

  test('trois rangements identiques créent une règle', () async {
    final db = DatabaseService.instance;
    for (var i = 0; i < 2; i++) {
      await db.insertTransaction(
          tx('a$i', 500, 'CB PIZZA ROMA', category: 'Restaurants'));
    }
    expect(await learnFromCorrection(
        tx('a1', 500, 'CB PIZZA ROMA', category: 'Restaurants')), isFalse);
    await db.insertTransaction(
        tx('a2', 500, 'CB PIZZA ROMA', category: 'Restaurants'));
    expect(await learnFromCorrection(
        tx('a2', 500, 'CB PIZZA ROMA', category: 'Restaurants')), isTrue);
    final rules = await db.buildRuleService();
    expect(rules.suggestCategory(tx('n', 700, 'PIZZA ROMA PARIS')),
        'Restaurants');
  });

  test('sous-catégorie rattachée à son parent', () {
    Category c(String id, String name, [String? parent]) => Category(
        id: id,
        name: name,
        color: '#000000',
        iconCodePoint: 0,
        parentId: parent,
        userId: 'primary',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026));
    expect(parentNames([c('1', 'Courses'), c('2', 'Bio', '1')]),
        {'Bio': 'Courses'});
  });

  test('montant inhabituel signalé, montant habituel ignoré', () {
    final now = DateTime(2026, 6, 10);
    final list = [
      for (var i = 0; i < 6; i++)
        tx('h$i', 1000, 'x', date: DateTime(2026, 5, i + 1)),
      tx('gros', 9000, 'y', date: DateTime(2026, 6, 9)),
      tx('normal', 1100, 'z', date: DateTime(2026, 6, 9)),
    ];
    final alerts = NotificationRules.checkUnusualAmounts(
        transactions: list, now: now);
    expect(alerts.single.id, 'inhabituel_gros');
  });

  test('le reste d’un budget se reporte sur deux mois', () async {
    final db = DatabaseService.instance;
    await db.setCategoryBudget('Loisirs', 100);
    await db.setCategoryBudgetCarryOver('Loisirs', true);
    await db.insertTransaction(tx('m1', 6000, 'x',
        category: 'Loisirs', date: DateTime(2026, 1, 5)));
    await db.insertTransaction(tx('m2', 5000, 'y',
        category: 'Loisirs', date: DateTime(2026, 2, 5)));
    // janvier : reste 40 ; février : 100 + 40 - 50 = 90 ; mars : 190.
    expect(await db.getEffectiveCategoryBudget('Loisirs', DateTime(2026, 3)),
        190);
  });

  test('renommer une catégorie suit les opérations et le budget', () async {
    final db = DatabaseService.instance;
    await db.insertTransaction(tx('r1', 500, 'x', category: 'Sorties'));
    await db.setCategoryBudget('Sorties', 80);
    await db.renameCategoryEverywhere('Sorties', 'Loisirs');
    expect((await db.getTransactions()).single.category, 'Loisirs');
    expect(await db.getCategoryBudget('Loisirs'), 80);
    expect(await db.getCategoryBudget('Sorties'), 0);
  });

  test('le rangement automatique respecte les catégories choisies', () async {
    final db = DatabaseService.instance;
    await db.insertCategoryRule(const TransactionRule(
        keywords: ['boulangerie'], category: 'Alimentation', userDefined: true));
    await db.insertTransaction(tx('a1', 500, 'Boulangerie', category: 'Autre'));
    await db.insertTransaction(tx('a2', 500, 'Boulangerie', category: 'Cadeaux'));
    expect(await AutopilotService.run(userId: 'primary'), 1);
    final after = {
      for (final t in await db.getTransactions()) t.id: t.category
    };
    expect(after, {'a1': 'Alimentation', 'a2': 'Cadeaux'});
  });

  test('fusionner garde le plafond de la catégorie d’arrivée', () async {
    final db = DatabaseService.instance;
    await db.setCategoryBudget('Bars', 30);
    await db.setCategoryBudget('Loisirs', 100);
    await db.insertTransaction(tx('f1', 500, 'x', category: 'Bars'));
    await db.renameCategoryEverywhere('Bars', 'Loisirs');
    expect((await db.getTransactions()).single.category, 'Loisirs');
    expect(await db.getCategoryBudget('Loisirs'), 100);
    expect(await db.getCategoryBudget('Bars'), 0);
  });
}
