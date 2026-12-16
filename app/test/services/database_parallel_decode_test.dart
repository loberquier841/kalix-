import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

void main() {
  test('le déchiffrement en parallèle rend exactement les mêmes transactions', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    AppScope.resetForTest();
    await AppScope.init();
    useMemoryKeyStore();
    final dir = await Directory.systemTemp.createTemp('kalix_parallel_');
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = p.join(dir.path, 'test.db');
    final threshold = DatabaseService.parallelDecodeThreshold;
    addTearDown(() async {
      DatabaseService.parallelDecodeThreshold = threshold;
      await DatabaseService.resetAndDeleteTestDatabase();
      DatabaseService.testDatabasePath = null;
      await dir.delete(recursive: true);
    });

    for (var i = 0; i < 103; i++) {
      await DatabaseService.instance.insertTransaction(Transaction(
        id: 'p$i',
        amountCents: 100 + i,
        category: 'Catégorie ${i % 7}',
        description: 'achat n°$i — café',
        notes: i.isEven ? 'note $i' : '',
        tags: i % 3 == 0 ? ['vacances', 't$i'] : const [],
        date: DateTime(2025, 1, 1).add(Duration(hours: i)),
        type: TransactionType.values[i % TransactionType.values.length],
      ));
    }

    List<String> snapshot(List<Transaction> txs) => [
          for (final t in txs)
            '${t.id}|${t.amountCents}|${t.category}|${t.description}|${t.notes}|'
                '${t.tags}|${t.date}|${t.type}|${t.accountId}',
        ];

    DatabaseService.parallelDecodeThreshold = 1 << 30;
    final sequential = snapshot(await DatabaseService.instance.getTransactions());
    DatabaseService.parallelDecodeThreshold = 1;
    final parallel = snapshot(await DatabaseService.instance.getTransactions());

    expect(parallel, hasLength(103));
    expect(parallel, sequential);
  });
}
