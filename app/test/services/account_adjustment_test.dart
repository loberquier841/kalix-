import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
    dir = await Directory.systemTemp.createTemp('kalix_adjust_');
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = p.join(dir.path, 'a.db');
    CryptoService.debugSetKey(null);
    CryptoService.useKeyStore(_MemoryKeyStore());
  });

  tearDown(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = null;
    await dir.delete(recursive: true);
  });

  test('un ajustement corrige le solde sans créer de transaction', () async {
    final account = await AccountService.create(
      name: 'Courant',
      type: AccountType.payment,
      initialBalanceCents: 10000,
    );
    await AccountService.update(account.copyWith(
        adjustments: [BalanceAdjustment(DateTime.now(), -2500)]));
    final balance = await AccountService.getBalance(account.id);
    expect(balance!.balanceCents, 7500);
    expect(balance.expenseCents, 0);
    expect(balance.account.type, AccountType.payment);
    expect(await DatabaseService.instance.getTransactions(), isEmpty);
  });

  test('deux portefeuilles d’espèces gardent des soldes séparés', () async {
    final a = await AccountService.create(
        name: 'Courses', type: AccountType.cash, initialBalanceCents: 4000);
    final b = await AccountService.create(
        name: 'Vacances', type: AccountType.cash, initialBalanceCents: 9000);
    expect((await AccountService.getBalance(a.id))!.balanceCents, 4000);
    expect((await AccountService.getBalance(b.id))!.balanceCents, 9000);
  });

  test('une enveloppe réserve sans gonfler le total', () async {
    final main = await AccountService.create(
        name: 'Courant', type: AccountType.checking, initialBalanceCents: 50000);
    final env = await AccountService.create(
        name: 'Vacances',
        type: AccountType.virtual,
        initialBalanceCents: 20000,
        parentId: main.id);
    final balances = await AccountService.getBalances();
    expect(totalsByCurrency(balances)['EUR'], 50000);
    expect(reservedOn(main.id, balances), 20000);
    expect((await AccountService.getAccount(env.id))!.parentId, main.id);
  });
}
