import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/models/wallet_card.dart';
import 'package:kalix/services/backup_service.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/wallet_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    final dir = Directory.systemTemp.createTempSync('kalix_full_');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => dir.path);
    CryptoService.useKeyStore(MemoryKeyStore());
    DatabaseService.testDatabasePath = '${dir.path}/full.db';
    await DatabaseService.resetAndDeleteTestDatabase();
  });

  test('la sauvegarde garde les comptes archivés et les cartes', () async {
    final db = DatabaseService.instance;
    final now = DateTime.utc(2026, 3, 1);
    await db.insertAccount(Account(
        id: 'vieux',
        name: 'Ancien livret',
        type: AccountType.savings,
        createdAt: now,
        updatedAt: now));
    await db.archiveAccount('vieux');
    await WalletService.instance.saveCard(WalletCard(
        id: 'c1',
        title: 'Fidélité',
        kind: WalletCardKind.loyalty,
        identifier: '123',
        createdAt: now,
        updatedAt: now));

    final data = await BackupService.collectData(userId: 'primary');
    expect(data.accounts.map((a) => a['id']), contains('vieux'));
    expect(data.walletCards.single['id'], 'c1');

    final json = await BackupService.createBackupJson(encrypt: false);
    await WalletService.instance.deleteCard('c1');
    final result = await BackupService.restoreFromJsonDetailed(json);
    expect(result.success, isTrue, reason: result.errorMessage);
    expect((await WalletService.instance.getCards()).single.title, 'Fidélité');
  });
}
