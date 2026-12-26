import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/services/backup_service.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/memory_key_store.dart';

/// Attaque : lire une sauvegarde ou le fichier de base sans passer par l'app.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  final store = MemoryKeyStore();

  setUpAll(() {
    dir = Directory.systemTemp.createTempSync('kalix_attack_');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => dir.path);
    DatabaseService.testDatabasePath = p.join(dir.path, 'attack.db');
  });

  test('ni la clé ni les libellés ne sont lisibles dans la base et la sauvegarde',
      () async {
    SharedPreferences.setMockInitialValues({});
    CryptoService.useKeyStore(store);
    await DatabaseService.resetAndDeleteTestDatabase();
    await DatabaseService.instance.insertAccount(Account(
      id: 'a1',
      name: 'CompteTresSecret',
      type: AccountType.checking,
      initialBalanceCents: 987654321,
      currency: 'EUR',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    ));
    final backup = await BackupService.createBackupJson(encrypt: true);
    final database = String.fromCharCodes(
        File(DatabaseService.testDatabasePath!).readAsBytesSync());

    expect(store.value, isNotNull);
    for (final content in [backup, database]) {
      expect(content, isNot(contains(store.value!)));
      expect(content, isNot(contains('CompteTresSecret')));
      expect(content, isNot(contains('987654321')));
    }

    // Même sauvegarde, autre appareil (autre clé) : refusée.
    CryptoService.useKeyStore(MemoryKeyStore());
    final result = await BackupService.validateBackupJson(backup);
    expect(result.isValid, isFalse);
  });
}
