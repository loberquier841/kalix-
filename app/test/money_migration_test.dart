import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';

class _MemoryKeyStore implements SecretKeyStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String keyBase64) async {
    value = keyBase64;
  }
  @override
  Future<void> delete() async {
    value = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late String dbPath;
  late _MemoryKeyStore keyStore;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('tena_cents_');
    dbPath = p.join(tempDir.path, 'cents.db');
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = dbPath;
    keyStore = _MemoryKeyStore();
    CryptoService.debugSetKey(null);
    CryptoService.useKeyStore(keyStore);
  });

  tearDown(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = null;
    if (tempDir.existsSync()) {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  });

  Future<void> seedV9Database() async {
    final db = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 9,
        onCreate: (db, v) async {
          await db.execute('''
            CREATE TABLE transactions (
              id TEXT PRIMARY KEY,
              amount REAL NOT NULL,
              category TEXT NOT NULL,
              description TEXT NOT NULL,
              date TEXT NOT NULL,
              type TEXT NOT NULL,
              notes TEXT NOT NULL DEFAULT '',
              is_deleted INTEGER NOT NULL DEFAULT 0,
              userId TEXT NOT NULL DEFAULT 'primary'
            )''');
          await db.execute('''
            CREATE TABLE budgets (
              id TEXT NOT NULL,
              category TEXT,
              amount_cents TEXT NOT NULL,
              is_deleted INTEGER NOT NULL DEFAULT 0,
              updated_at TEXT NOT NULL,
              userId TEXT NOT NULL DEFAULT 'primary',
              PRIMARY KEY (id, userId)
            )''');
        },
      ),
    );

    await db.insert('transactions', {
      'id': 'legacy_1',
      'amount': await CryptoService.encryptNumber(12.5),
      'category': await CryptoService.encrypt('Courses'),
      'description': await CryptoService.encrypt('Pain'),
      'date': await CryptoService.encrypt('2026-02-01T10:00:00.000Z'),
      'type': await CryptoService.encrypt('expense'),
      'notes': await CryptoService.encrypt(''),
      'is_deleted': 0,
      'userId': 'primary',
    });
    await db.insert('transactions', {
      'id': 'legacy_2',
      'amount': await CryptoService.encryptNumber(1000.10),
      'category': await CryptoService.encrypt('Salaire'),
      'description': await CryptoService.encrypt('Février'),
      'date': await CryptoService.encrypt('2026-02-02T08:00:00.000Z'),
      'type': await CryptoService.encrypt('income'),
      'notes': await CryptoService.encrypt(''),
      'is_deleted': 0,
      'userId': 'primary',
    });
    await db.insert('budgets', {
      'id': 'global',
      'category': null,
      'amount_cents': await CryptoService.encryptNumber(500.25),
      'is_deleted': 0,
      'updated_at': '2026-02-01T00:00:00Z',
      'userId': 'primary',
    });
    await db.close();
  }

  test('v9 -> v10 : montants convertis en centimes, colonne legacy intacte', () async {
    await seedV9Database();

    final svc = DatabaseService.instance;
    final txs = await svc.getTransactions();
    final byId = {for (final t in txs) t.id: t};

    expect(byId['legacy_1']!.amountCents, 1250);
    expect(byId['legacy_1']!.amount, 12.5);
    expect(byId['legacy_2']!.amountCents, 100010);

    final db = await svc.database;
    final raw = await db.query('transactions', where: 'id = ?', whereArgs: ['legacy_1']);
    // Le montant canonique est chiffré et contient un entier de centimes.
    final centsClear = await CryptoService.decrypt('${raw.single['amount_cents']}');
    expect(centsClear, '1250');
    // L'ancienne colonne `amount` n'est ni supprimée ni réécrite.
    expect(raw.single['amount'].toString(), startsWith('tena1:'));

    expect(await svc.getGlobalBudget(), closeTo(500.25, 0.0001));

    final rawBudget = await db.query('budgets', where: 'id = ?', whereArgs: ['global']);
    final budgetClear = await CryptoService.decrypt('${rawBudget.single['amount_cents']}');
    expect(budgetClear, '50025');
  });

  test('les nouvelles écritures stockent un entier de centimes', () async {
    final svc = DatabaseService.instance;
    await svc.insertTransaction(Transaction(
      id: 'new_1',
      amountCents: 1999,
      category: 'A',
      description: 'Nouveau',
      date: DateTime.utc(2026, 3, 1),
      type: TransactionType.expense,
    ));

    final db = await svc.database;
    final raw = await db.query('transactions', where: 'id = ?', whereArgs: ['new_1']);
    expect(await CryptoService.decrypt('${raw.single['amount_cents']}'), '1999');
    expect(await CryptoService.decryptNumber('${raw.single['amount']}'), 19.99);

    final reread = (await svc.getTransactions()).single;
    expect(reread.amountCents, 1999);
  });

  test('import CSV accepte les montants français et stocke des centimes exacts', () async {
    final svc = DatabaseService.instance;
    const csv = 'id,amount,category,description,date,type,isDeleted,notes\n'
        'csv_1,"1 234,56",Courses,Supermarché,2026-04-01,expense,0,\n';
    final imported = await svc.importTransactionsFromCsv(csv);
    expect(imported, 1);

    final tx = (await svc.getTransactions()).single;
    expect(tx.amountCents, 123456);
  });

  test('budget : API en euros, stockage en centimes entiers', () async {
    final svc = DatabaseService.instance;
    await svc.setGlobalBudget(1234.56);
    expect(await svc.getGlobalBudget(), closeTo(1234.56, 0.0001));

    final db = await svc.database;
    final raw = await db.query('budgets', where: 'id = ?', whereArgs: ['global']);
    expect(await CryptoService.decrypt('${raw.single['amount_cents']}'), '123456');
  });
}
