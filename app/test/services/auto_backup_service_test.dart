import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/auto_backup_service.dart';
import 'package:kalix/services/backup_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

void main() {
  late Directory dir;
  final db = DatabaseService.instance;
  Future<File?> run(int day) =>
      AutoBackupService.runIfDue(userId: 'primary', at: DateTime(2026, 12, day), inDirectory: dir.path);
  Future<void> addExpense() => db.insertTransaction(Transaction(
        id: 'pain',
        amountCents: 150,
        category: 'Alimentation',
        description: 'Pain',
        date: DateTime(2026, 12, 1),
        type: TransactionType.expense,
      ));

  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    AppScope.resetForTest();
    await AppScope.init();
    useMemoryKeyStore();
    dir = await Directory.systemTemp.createTemp('kalix_autobackup_');
    DatabaseService.testDatabasePath = p.join(dir.path, 'test.db');
    await DatabaseService.resetAndDeleteTestDatabase();
    BackupService.testBackupDirectory = dir.path;
  });
  tearDown(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = null;
    BackupService.testBackupDirectory = null;
    await dir.delete(recursive: true);
  });

  test('rien tant que la base est vide', () async {
    expect(await run(1), isNull);
  });

  test('une seule par jour, chiffrée et restaurable', () async {
    await addExpense();
    final file = await run(1);
    expect(file, isNotNull);
    expect(await file!.readAsString(), isNot(contains('Pain')));
    expect(await run(1), isNull);

    await db.purgeTransaction('pain');
    final result = await BackupService.restoreFromFileDetailed(file);
    expect(result.success, isTrue);
    expect((await db.getTransactions()).single.description, 'Pain');
  });

  test('garde les sept dernières et ne touche pas aux autres fichiers', () async {
    await addExpense();
    final manual = await BackupService.createBackupFile(
        encrypt: true, directory: dir.path, fileName: 'ma_sauvegarde');
    for (var day = 1; day <= 10; day++) {
      await run(day);
    }
    final names = [
      for (final f in await BackupService.listBackupFiles(directory: dir.path))
        p.basename(f.path),
    ];
    final auto = names.where((n) => n.startsWith('kalix_auto_primary_')).toList()
      ..sort();
    expect(auto, hasLength(7));
    expect(auto.first, contains('2026-12-04'));
    expect(await manual.exists(), isTrue);
  });

  test('coupée, elle ne fait rien', () async {
    await addExpense();
    await AutoBackupService.setEnabled(false, userId: 'primary');
    expect(await run(1), isNull);
  });
}
