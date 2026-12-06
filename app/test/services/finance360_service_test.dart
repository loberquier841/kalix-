import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import 'package:kalix/models/finance_entry.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/finance360_service.dart';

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

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('tena_finance_');
    dbPath = p.join(tempDir.path, 'finance.db');
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = dbPath;
    CryptoService.debugSetKey(null);
    CryptoService.useKeyStore(_MemoryKeyStore());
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

  FinanceEntry entry({
    required String id,
    required FinanceEntryKind kind,
    required int cents,
    String name = 'Compte',
  }) {
    final now = DateTime.now().toUtc().toIso8601String();
    return FinanceEntry(
      id: id,
      kind: kind,
      subtype: kind == FinanceEntryKind.liability ? 'loan' : 'current',
      name: name,
      institution: 'Banque Test',
      amountCents: cents,
      notes: 'note privée',
      createdAt: now,
      updatedAt: now,
    );
  }

  test('les entrées sont chiffrées au repos et relues en centimes', () async {
    final svc = DatabaseService.instance;
    await svc.insertFinanceEntry(entry(
      id: 'fe1',
      kind: FinanceEntryKind.account,
      cents: 125055,
      name: 'Compte joint',
    ));

    final db = await svc.database;
    final raw = await db.query('finance_entries', where: 'id = ?', whereArgs: ['fe1']);
    expect(raw.single['name'].toString(), startsWith('tena1:'));
    expect(raw.single['institution'].toString(), startsWith('tena1:'));
    expect(raw.single['notes'].toString(), startsWith('tena1:'));
    expect(await CryptoService.decrypt('${raw.single['amount_cents']}'), '125055');

    final reread = (await svc.getFinanceEntries()).single;
    expect(reread.name, 'Compte joint');
    expect(reread.institution, 'Banque Test');
    expect(reread.amountCents, 125055);
    expect(reread.notes, 'note privée');
  });

  test('le snapshot calcule actifs, passifs et patrimoine net', () async {
    await Finance360Service.save(entry(
      id: 'a1',
      kind: FinanceEntryKind.account,
      cents: 200000,
    ));
    await Finance360Service.save(entry(
      id: 'a2',
      kind: FinanceEntryKind.asset,
      cents: 15000000,
    ));
    await Finance360Service.save(entry(
      id: 'l1',
      kind: FinanceEntryKind.liability,
      cents: 8000000,
    ));

    final snapshot = await Finance360Service.load(DateTime.now());
    expect(snapshot.assetsCents, 15200000);
    expect(snapshot.liabilitiesCents, 8000000);
    expect(snapshot.netWorthCents, 7200000);
    expect(snapshot.entries.length, 3);
  });

  test('archivage conserve la donnée et la retire des totaux', () async {
    await Finance360Service.save(entry(
      id: 'a1',
      kind: FinanceEntryKind.account,
      cents: 100000,
    ));
    await Finance360Service.save(entry(
      id: 'a2',
      kind: FinanceEntryKind.account,
      cents: 50000,
    ));

    expect(await Finance360Service.archive('a1'), isTrue);

    final active = await DatabaseService.instance.getFinanceEntries(includeArchived: false);
    expect(active.map((e) => e.id), ['a2']);

    final snapshot = await Finance360Service.load(DateTime.now());
    expect(snapshot.assetsCents, 50000);

    // La ligne archivée existe toujours et peut être restaurée.
    final all = await DatabaseService.instance.getFinanceEntries();
    expect(all.length, 2);
    expect(await Finance360Service.restore('a1'), isTrue);
    expect((await Finance360Service.load(DateTime.now())).assetsCents, 150000);
  });

  test('isolation par profil', () async {
    final svc = DatabaseService.instance;
    await svc.insertFinanceEntry(
      entry(id: 'mine', kind: FinanceEntryKind.account, cents: 1000),
      userId: 'alice',
    );
    await svc.insertFinanceEntry(
      entry(id: 'other', kind: FinanceEntryKind.account, cents: 2000),
      userId: 'bob',
    );

    expect((await svc.getFinanceEntries(userId: 'alice')).map((e) => e.id), ['mine']);
    expect((await svc.getFinanceEntries(userId: 'bob')).map((e) => e.id), ['other']);
  });

  test('mise à jour d’une entrée existante', () async {
    await Finance360Service.save(entry(
      id: 'a1',
      kind: FinanceEntryKind.account,
      cents: 1000,
    ));
    await Finance360Service.save(entry(
      id: 'a1',
      kind: FinanceEntryKind.account,
      cents: 2500,
      name: 'Compte mis à jour',
    ));

    final all = await DatabaseService.instance.getFinanceEntries();
    expect(all.length, 1);
    expect(all.single.amountCents, 2500);
    expect(all.single.name, 'Compte mis à jour');
  });
}
