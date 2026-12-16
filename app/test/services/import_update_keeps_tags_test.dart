import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/import_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

void main() {
  test('réimporter son propre export CSV ne supprime pas les étiquettes', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    AppScope.resetForTest();
    await AppScope.init();
    useMemoryKeyStore();
    final dir = await Directory.systemTemp.createTemp('kalix_import_tags_');
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = p.join(dir.path, 'test.db');
    addTearDown(() async {
      await DatabaseService.resetAndDeleteTestDatabase();
      DatabaseService.testDatabasePath = null;
      await dir.delete(recursive: true);
    });

    final db = DatabaseService.instance;
    await db.insertTransaction(Transaction(
      id: 'hotel',
      amountCents: 12000,
      category: 'Loisirs',
      description: 'Hôtel',
      date: DateTime(2026, 7, 2),
      type: TransactionType.expense,
      tags: const ['vacances', 'été'],
    ));

    const csv = 'id;date;libelle;montant;type;categorie\n'
        'hotel;02/07/2026;Hôtel Nice;-120,00;expense;Loisirs\n';
    final analysis = ImportService.analyzeCsv(csv, existingIds: {'hotel': 'primary'});
    final prepared = analysis.rows.single.prepared!;
    expect(prepared.canonicalIdUpdate, isTrue);

    final result = await db.commitImportPlan([prepared]);
    expect(result.updated, 1);

    final after = (await db.getTransactions()).single;
    expect(after.description, 'Hôtel Nice');
    expect(after.tags, ['vacances', 'été']);
  });

  test('la colonne étiquettes d’un CSV est reprise', () {
    const csv = 'date;libelle;montant;categorie;tags\n'
        '02/07/2026;Hôtel;-120,00;Loisirs;"vacances, été"\n'
        '03/07/2026;Pain;-1,50;Alimentation;\n';
    final rows = ImportService.analyzeCsv(csv).rows;
    expect(rows.first.prepared!.tags, ['vacances', 'été']);
    expect(rows.first.prepared!.toTransaction().tags, ['vacances', 'été']);
    expect(rows.last.prepared!.tags, isEmpty);
  });

}
