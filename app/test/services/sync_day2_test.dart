import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/category.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/device_identity.dart';
import 'package:kalix/services/linked_sync_service.dart';
import 'package:kalix/services/local_sync_service.dart';
import 'package:kalix/services/sync_delta.dart';
import 'package:kalix/services/sync_discovery.dart';
import 'package:kalix/services/sync_journal.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

Map<String, dynamic> _rows(Map<String, String> stamps) => {
      'transactions': [
        for (final e in stamps.entries) {'id': e.key, 'updatedAt': e.value},
      ],
    };

void main() {
  const t1 = '2026-12-01T10:00:00.000Z';
  const t2 = '2026-12-02T10:00:00.000Z';
  const t3 = '2026-12-03T10:00:00.000Z';

  test('un appareil s’ajoute puis se retire, quelle que soit sa plateforme', () async {
    SharedPreferences.setMockInitialValues({});
    final service = LocalSyncService.instance;
    for (final platform in ['macos', 'android', 'ios', 'linux', 'windows', 'inconnue']) {
      await service.pairDevice(
          deviceId: platform, deviceName: 'x', platform: platform, userId: 'u');
    }
    expect(await service.getPairedDevices(userId: 'u'), hasLength(6));
    await service.removeDevice(deviceId: 'ios', userId: 'u');
    expect((await service.getPairedDevices(userId: 'u')).map((d) => d.platform),
        isNot(contains('ios')));
  });

  test('l’identité de l’appareil est stable', () async {
    SharedPreferences.setMockInitialValues({});
    final a = await DeviceIdentity.current();
    expect((await DeviceIdentity.current()).id, a.id);
    expect(DeviceIdentity.fromJson(a.toJson())!.id, a.id);
    expect(DeviceIdentity.fromJson({'name': 'sans identifiant'}), isNull);
  });

  test('seul ce qui manque à l’autre est envoyé', () {
    final sent = SyncDelta.filter(_rows({'a': t1, 'b': t2, 'c': t1}), {'a': t1, 'b': t1});
    expect(SyncDelta.manifest(sent), {'b': t2, 'c': t1});
  });

  test('un conflit n’est compté que si les deux côtés ont changé', () {
    expect(
      SyncDelta.conflicts(
        local: {'a': t2, 'b': t2, 'c': t1},
        incoming: {'a': t3, 'b': t1, 'c': t2},
        agreed: {'a': t1, 'b': t1, 'c': t1},
      ),
      1,
    );
  });

  test('deux instances : envoi incrémental, identités et conflits remontés', () async {
    const code = 'ABCDEFGH12345678';
    SyncExchange? atHost;
    SyncExchange? atClient;
    Map<String, dynamic>? hostReceived;
    final host = await SyncHost.start(
      code: code,
      port: 0,
      identity: const DeviceIdentity('h', 'Principal', 'macos'),
      onExchange: (e) => atHost = e,
      snapshot: () async => _rows({'a': t3, 'b': t1}),
      apply: (data) async {
        hostReceived = data;
        return 0;
      },
    );
    addTearDown(host.stop);
    await SyncClient.syncOnce(
      address: '127.0.0.1:${host.port}',
      code: code,
      identity: const DeviceIdentity('c', 'Téléphone', 'android'),
      known: {'a': t1, 'b': t1},
      onExchange: (e) => atClient = e,
      snapshot: () async => _rows({'a': t2, 'b': t1}),
      apply: (_) async => 1,
    );
    expect(SyncDelta.manifest(hostReceived!), {'a': t2}); // « b » déjà connu
    expect(atClient!.peer!.platform, 'macos');
    expect(atHost!.peer!.name, 'Téléphone');
    expect(atClient!.received, {'transactions': 1});
    expect(atClient!.conflicts, 1);
    expect(atClient!.peerManifest, {'a': t3, 'b': t1});
  });

  test('le journal garde une entrée complète et lisible', () async {
    SharedPreferences.setMockInitialValues({});
    await SyncJournal.add(
      SyncJournalEntry(
        at: DateTime(2026, 12, 26, 19, 30),
        deviceName: 'Téléphone',
        platform: 'android',
        sent: const {'transactions': 3},
        received: const {'accounts': 1},
        changed: 1,
      ),
      userId: 'u',
    );
    final entry = (await SyncJournal.entries(userId: 'u')).single;
    expect(entry.deviceName, 'Téléphone');
    expect(SyncJournalEntry.describe(entry.sent), '3 transactions');
    expect(SyncJournalEntry.describe(entry.received), '1 comptes');
  });

  test('le principal est retrouvé par diffusion, avec le bon code seulement', () async {
    final responder = await SyncDiscovery.respond(code: 'BONCODE', syncPort: 5555, listenPort: 0);
    addTearDown(responder.close);
    Future<String?> ask(String code) => SyncDiscovery.find(code,
        target: InternetAddress.loopbackIPv4,
        targetPort: responder.port,
        timeout: const Duration(milliseconds: 800));
    expect(await ask('BONCODE'), '127.0.0.1:5555');
    expect(await ask('MAUVAIS'), isNull);
  });

  group('deux bases', () {
    late Directory dir;
    final db = DatabaseService.instance;

    Future<void> device(String name) async {
      DatabaseService.resetForTesting();
      DatabaseService.testDatabasePath = p.join(dir.path, '$name.db');
      await db.database;
    }

    setUp(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({});
      AppScope.resetForTest();
      await AppScope.init();
      useMemoryKeyStore();
      dir = await Directory.systemTemp.createTemp('kalix_sync2_');
      await DatabaseService.resetAndDeleteTestDatabase();
      await device('mac');
    });
    tearDown(() async {
      await DatabaseService.resetAndDeleteTestDatabase();
      DatabaseService.testDatabasePath = null;
      await dir.delete(recursive: true);
    });

    test('une transaction purgée ne revient pas de l’autre appareil', () async {
      await db.insertTransaction(Transaction(
          id: 'pain', amountCents: 150, category: 'Alimentation',
          description: 'Pain', date: DateTime(2026, 12, 26), type: TransactionType.expense));
      final before = await db.syncSnapshot();
      await db.purgeTransaction('pain');
      // L'autre appareil renvoie encore son ancienne copie.
      await db.applySyncSnapshot(before);
      expect(await db.getTransactions(includeDeleted: true), isEmpty);
      final after = await db.syncSnapshot();
      expect(after['purged'], ['pain']);
      // Chez lui, la suppression s'applique (mêmes préférences vidées).
      SharedPreferences.setMockInitialValues({});
      await device('android');
      await db.applySyncSnapshot(before);
      expect(await db.getTransactions(), hasLength(1));
      await db.applySyncSnapshot(after);
      expect(await db.getTransactions(includeDeleted: true), isEmpty);
    });

    test('renommer une catégorie ne crée pas de doublon', () async {
      final created = DateTime.utc(2026, 1, 1);
      Map<String, dynamic> remote(String name, DateTime updated) => {
            'categories': [
              Category(userId: 'primary', id: 'ailleurs', name: name, createdAt: created, updatedAt: updated)
                  .toJson(),
            ],
          };
      await db.applySyncSnapshot(remote('Courses', created));
      final count = (await db.getCategories()).length;
      final local = (await db.getCategories()).firstWhere((c) => c.name == 'Courses');
      // La même catégorie, connue ici sous un autre identifiant, puis renommée là-bas.
      await db.applySyncSnapshot({
        'categories': [
          Category(userId: 'primary', id: 'jumelle', name: 'Courses', createdAt: created, updatedAt: created).toJson(),
        ],
      });
      await db.applySyncSnapshot({
        'categories': [
          Category(userId: 'primary', id: 'jumelle', name: 'Supermarché', createdAt: created, updatedAt: DateTime.utc(2026, 6, 1))
              .toJson(),
        ],
      });
      final after = await db.getCategories();
      expect(after, hasLength(count));
      expect(after.firstWhere((c) => c.id == local.id).name, 'Supermarché');
    });
  });
}
