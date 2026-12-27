import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:kalix/models/banking/bank_connection.dart';
import 'package:kalix/models/banking/bank_transaction.dart';
import 'package:kalix/services/banking/remote_bank_connector.dart';
import 'package:kalix/services/banking/remote_bank_service.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';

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

  late Directory tempDir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('kalix_remote_bank_');
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = p.join(tempDir.path, 'bank.db');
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

  test('l’URL distante doit être HTTPS sauf sur la boucle locale', () {
    expect(
      BankConnectorSettings.validateBaseUrl('http://bank.example.com'),
      isNotNull,
    );
    expect(
      BankConnectorSettings.validateBaseUrl('https://bank.example.com'),
      isNull,
    );
    expect(
      BankConnectorSettings.validateBaseUrl('http://127.0.0.1:8080'),
      isNull,
    );
  });

  test('les erreurs du connecteur sont traduites sans secret', () async {
    final client = MockClient((request) async {
      return http.Response(
        '{"error":{"status":429,"summary":"Trop de requêtes","detail":"Quota dépassé"}}',
        429,
        headers: {'content-type': 'application/json'},
      );
    });
    final connector = RemoteBankConnector(
      client: client,
      baseUrl: 'https://bank.example.com',
    );
    expect(
      () => connector.listInstitutions(),
      throwsA(
        isA<BankConnectorException>()
            .having((e) => e.statusCode, 'statusCode', 429)
            .having((e) => e.message, 'message', contains('Quota dépassé')),
      ),
    );
  });

  test('le flux complet configure, autorise, importe puis révoque', () async {
    final requests = <String>[];
    final client = MockClient((request) async {
      requests.add('${request.method} ${request.url.path}');
      switch (request.method) {
        case 'POST':
          return http.Response(
            '{"sessionId":"req_1","requisitionId":"req_1",'
            '"link":"https://bank.example.com/auth/req_1","status":"CR"}',
            201,
            headers: {'content-type': 'application/json'},
          );
        case 'DELETE':
          return http.Response('{"deleted":true}', 200,
              headers: {'content-type': 'application/json'});
        default:
          break;
      }
      if (request.url.path == '/sessions/req_1') {
        return http.Response(
          '{"status":"ln","rawStatus":"LN","accounts":["ACC1"]}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/accounts/ACC1/details') {
        return http.Response(
          '{"id":"ACC1","name":"Compte test","iban":"FR76XXXX",'
          '"currency":"EUR","ownerName":"Titulaire","status":"READY"}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/accounts/ACC1/balances') {
        return http.Response(
          '{"balances":[{"balanceType":"closingBooked","amount":12345,'
          '"currency":"EUR"}],"amount":12345,"currency":"EUR"}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/accounts/ACC1/transactions') {
        return http.Response(
          '{"transactions":['
          '{"id":"tx1","label":"Café","bookingDate":"2026-01-02",'
          '"amount":-450,"currency":"EUR","bookingStatus":"booked","fingerprint":"a"},'
          '{"id":"tx1","label":"Café","bookingDate":"2026-01-02",'
          '"amount":-450,"currency":"EUR","bookingStatus":"pending","fingerprint":"a"},'
          '{"id":"tx2","label":"Salaire","valueDate":"2026-01-03",'
          '"amount":200000,"currency":"EUR","bookingStatus":"pending","fingerprint":"b"}'
          '],"bookedCount":1,"pendingCount":2,"duplicateCount":1}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{"error":{"detail":"Inconnu"}}', 404,
          headers: {'content-type': 'application/json'});
    });

    final service = await RemoteBankService.configureAndCreate(
      url: 'https://bank.example.com',
      client: client,
    );

    final connection = await service.beginSession(
      institutionId: 'SANDBOXFINANCE_SFIN0000',
      reference: 'TEST-REF',
    );
    expect(connection.status, same(BankConnectionStatus.pending));
    expect(connection.settings['sessionId'], 'req_1');

    final refreshed = await service.refreshSession(connection.id);
    expect(refreshed.status, same(BankConnectionStatus.connected));
    expect(refreshed.externalAccountId, 'ACC1');

    final overview = await service.getOverview('ACC1');
    expect(overview.details.name, 'Compte test');
    expect(overview.primaryBalance?.amountCents, 12345);

    final first = await service.importTransactions(
      connectionId: connection.id,
      localAccountId: 'default',
    );
    expect(first.imported, 2);
    expect(first.duplicates, 1);

    final second = await service.importTransactions(
      connectionId: connection.id,
      localAccountId: 'default',
    );
    expect(second.imported, 0);
    expect(second.duplicates, 3);

    final connections = await service.getConnections();
    expect(connections, hasLength(1));
    expect(connections.single.lastSyncAt, isNotNull);

    final purged = await service.disconnect(
      connectionId: connection.id,
      deleteImportedData: true,
    );
    expect(purged, 2);
    expect(await service.getConnections(), isEmpty);
    expect(requests, contains('DELETE /sessions/req_1'));
  });

  test(
      'une opération « en attente » passe à « comptabilisée » lors d’un nouvel import (KALIX-F03551–03600)',
      () async {
    var bookingStatus = 'pending';
    final client = MockClient((request) async {
      switch (request.method) {
        case 'POST':
          return http.Response(
            '{"sessionId":"req_1","requisitionId":"req_1",'
            '"link":"https://bank.example.com/auth/req_1","status":"CR"}',
            201,
            headers: {'content-type': 'application/json'},
          );
        default:
          break;
      }
      if (request.url.path == '/sessions/req_1') {
        return http.Response(
          '{"status":"ln","rawStatus":"LN","accounts":["ACC1"]}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/accounts/ACC1/details') {
        return http.Response(
          '{"id":"ACC1","name":"Compte test","iban":"FR76XXXX",'
          '"currency":"EUR","ownerName":"Titulaire","status":"READY"}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/accounts/ACC1/transactions') {
        return http.Response(
          '{"transactions":['
          '{"id":"tx1","label":"Virement","bookingDate":"2026-01-02",'
          '"amount":-450,"currency":"EUR","bookingStatus":"$bookingStatus","fingerprint":"a"}'
          '],"bookedCount":0,"pendingCount":0,"duplicateCount":0}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{"error":{"detail":"Inconnu"}}', 404,
          headers: {'content-type': 'application/json'});
    });

    final service = await RemoteBankService.configureAndCreate(
      url: 'https://bank.example.com',
      client: client,
    );
    final connection = await service.beginSession(
      institutionId: 'SANDBOXFINANCE_SFIN0000',
      reference: 'TEST-REF',
    );
    await service.refreshSession(connection.id);

    final first = await service.importTransactions(
      connectionId: connection.id,
      localAccountId: 'default',
    );
    expect(first.imported, 1);

    final pendingList = await DatabaseService.instance.getBankTransactions();
    expect(pendingList.single.status, BankTransactionStatus.pending);

    bookingStatus = 'booked';
    final second = await service.importTransactions(
      connectionId: connection.id,
      localAccountId: 'default',
    );
    expect(second.imported, 0);
    expect(second.duplicates, 1);

    final clearedList = await DatabaseService.instance.getBankTransactions();
    expect(clearedList.single.status, BankTransactionStatus.cleared);
  });

  test('une opération en attente que la banque ne renvoie plus est annulée',
      () async {
    var gone = false;
    final client = MockClient((request) async {
      switch (request.method) {
        case 'POST':
          return http.Response(
            '{"sessionId":"req_1","requisitionId":"req_1",'
            '"link":"https://bank.example.com/auth/req_1","status":"CR"}',
            201,
            headers: {'content-type': 'application/json'},
          );
        default:
          break;
      }
      if (request.url.path == '/sessions/req_1') {
        return http.Response(
          '{"status":"ln","rawStatus":"LN","accounts":["ACC1"]}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/accounts/ACC1/details') {
        return http.Response(
          '{"id":"ACC1","name":"Compte test","iban":"FR76XXXX",'
          '"currency":"EUR","ownerName":"Titulaire","status":"READY"}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/accounts/ACC1/transactions') {
        return http.Response(
          '{"transactions":['
          '{"id":"${gone ? 'tx2' : 'tx1'}","label":"${gone ? 'Autre' : 'Virement'}",'
          '"bookingDate":"2026-01-02","amount":-450,"currency":"EUR",'
          '"bookingStatus":"${gone ? 'booked' : 'pending'}","fingerprint":"a"}'
          '],"bookedCount":0,"pendingCount":0,"duplicateCount":0}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{"error":{"detail":"Inconnu"}}', 404,
          headers: {'content-type': 'application/json'});
    });

    final service = await RemoteBankService.configureAndCreate(
      url: 'https://bank.example.com',
      client: client,
    );
    final connection = await service.beginSession(
      institutionId: 'SANDBOXFINANCE_SFIN0000',
      reference: 'TEST-REF',
    );
    await service.refreshSession(connection.id);

    Future<void> sync() => service.importTransactions(
        connectionId: connection.id, localAccountId: 'default');
    await sync();
    gone = true;
    await sync();

    final all = await DatabaseService.instance.getBankTransactions();
    expect(all.firstWhere((t) => t.label == 'Virement').status,
        BankTransactionStatus.cancelled);
    expect(all.firstWhere((t) => t.label == 'Autre').status,
        BankTransactionStatus.cleared);
  });
}
