import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/banking/bank_auto_sync.dart';
import 'package:kalix/services/banking/remote_bank_connector.dart';
import 'package:kalix/services/banking/remote_bank_service.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/kalix_cloud_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../../helpers/memory_key_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    CryptoService.debugSetKey(null);
    CryptoService.useKeyStore(MemoryKeyStore());
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    dir = await Directory.systemTemp.createTemp('kalix_bank_auto');
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = p.join(dir.path, 'a.db');
  });

  tearDown(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = null;
    await dir.delete(recursive: true);
  });

  test('les opérations arrivent seules, sans doublon, solde de la banque',
      () async {
    final db = DatabaseService.instance;
    final day = DateTime.now().subtract(const Duration(days: 2));
    final iso = day.toIso8601String().substring(0, 10);
    // Déjà saisie à la main : elle doit être rapprochée, pas recopiée.
    await db.insertTransaction(Transaction(
        id: 'main',
        amountCents: 550,
        category: 'Alimentation',
        description: 'Boulangerie',
        date: day,
        type: TransactionType.expense));
    final client = MockClient((request) async {
      final path = request.url.path;
      Object body = {
        'sessionId': 's1',
        'requisitionId': 's1',
        'link': 'https://banque.example/s',
        'status': request.method == 'POST' ? 'created' : 'linked',
        'accounts': request.method == 'POST' ? [] : ['7'],
      };
      if (path.endsWith('/details')) body = {'id': '7', 'name': 'Courant'};
      if (path.endsWith('/balances')) {
        body = {
          'balances': [
            {'balanceType': 'closingBooked', 'amount': 100000, 'currency': 'EUR'}
          ]
        };
      }
      if (path.endsWith('/transactions')) {
        body = {
          'transactions': [
            {'id': '1', 'amount': -550, 'date': iso, 'label': 'Boulangerie'},
            {'id': '2', 'amount': -2000, 'date': iso, 'label': 'Carburant'},
            {'id': '3', 'amount': 5000, 'date': iso, 'label': 'Virement'},
          ]
        };
      }
      return http.Response(jsonEncode(body), request.method == 'POST' ? 201 : 200,
          headers: {'content-type': 'application/json'});
    });
    final prefs = await SharedPreferences.getInstance();
    final bank = RemoteBankService(
        connector: RemoteBankConnector(
            client: client, baseUrl: 'https://kalix.example/api/bank'),
        prefs: prefs);
    await bank.beginSession(institutionId: 'x');
    final cloud = KalixCloudService(baseUrl: 'https://kalix.example');

    expect(await BankAutoSync.runIfDue(cloud, service: bank), 2);
    var account = (await db.getAccountBalances()).singleWhere(
        (b) => b.account.name == 'Courant');
    expect(account.balanceCents, 100000);
    expect((await db.getTransactions()).length, 3);

    // Relance trop tôt puis après le délai : rien en double.
    expect(await BankAutoSync.runIfDue(cloud, service: bank), 0);
    expect(
        await BankAutoSync.runIfDue(cloud,
            service: bank, now: DateTime.now().add(const Duration(hours: 5))),
        0);
    expect((await db.getTransactions()).length, 3);
    account = (await db.getAccountBalances())
        .singleWhere((b) => b.account.name == 'Courant');
    expect(account.balanceCents, 100000);
  });

  test('tous les comptes, en attente revue tout de suite, déconnexion réelle',
      () async {
    final db = DatabaseService.instance;
    final iso = DateTime.now()
        .subtract(const Duration(days: 2))
        .toIso8601String()
        .substring(0, 10);
    var linked = false;
    final deleted = <String>[];
    final client = MockClient((request) async {
      final path = request.url.path;
      final id = path.split('/').reversed.elementAt(1);
      if (request.method == 'DELETE') {
        deleted.add(request.url.queryParameters['accounts'] ?? '');
      }
      Object body = {
        'sessionId': 's1',
        'requisitionId': 's1',
        'link': 'https://banque.example/s',
        'status': linked ? 'linked' : 'pending',
        'accounts': linked ? ['7', '8'] : [],
        'problem': linked ? 'Confirme ton identité auprès de la banque.' : null,
      };
      if (path.endsWith('/details')) body = {'id': id, 'name': 'Compte $id'};
      if (path.endsWith('/balances')) {
        body = {
          'balances': [
            {'balanceType': 'closingBooked', 'amount': 1000, 'currency': 'EUR'}
          ]
        };
      }
      if (path.endsWith('/transactions')) {
        // Même montant, même libellé, même jour sur les deux comptes.
        body = {
          'transactions': [
            {'id': id, 'amount': -550, 'date': iso, 'label': 'Boulangerie'}
          ]
        };
      }
      return http.Response.bytes(utf8.encode(jsonEncode(body)),
          request.method == 'POST' ? 201 : 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });
    final prefs = await SharedPreferences.getInstance();
    final bank = RemoteBankService(
        connector: RemoteBankConnector(
            client: client, baseUrl: 'https://kalix.example/api/bank'),
        prefs: prefs);
    final started = await bank.beginSession(institutionId: 'x');
    final cloud = KalixCloudService(baseUrl: 'https://kalix.example');

    expect(await BankAutoSync.runIfDue(cloud, service: bank), 0);
    linked = true;
    expect(await BankAutoSync.runIfDue(cloud, service: bank), 2);
    expect(
        (await db.getAccountBalances())
            .where((b) => b.account.id.startsWith('bank_'))
            .map((b) => b.balanceCents),
        [1000, 1000]);
    expect((await db.getTransactions()).length, 2);
    final saved = (await bank.getConnections()).single;
    expect(saved.accountLinks.keys, ['7', '8']);
    expect(saved.lastError, 'Confirme ton identité auprès de la banque.');

    await bank.disconnect(connectionId: started.id);
    expect(deleted, ['7,8']);
  });
}
