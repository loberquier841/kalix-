import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/period_budget.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/backup_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/transaction_rule_service.dart';
import 'package:kalix/services/wifi_transfer_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

void main() {
  late Directory dir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppScope.resetForTest();
    await AppScope.init();
    useMemoryKeyStore();
    dir = await Directory.systemTemp.createTemp('kalix_wifi_');
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = p.join(dir.path, 'emetteur.db');
    BackupService.testBackupDirectory = dir.path;
    await DatabaseService.instance.insertTransaction(Transaction(
      id: 'wifi-1',
      amount: 12.34,
      category: 'Courses',
      description: 'depuis le Mac',
      date: DateTime(2026, 5, 1),
      type: TransactionType.expense,
    ));
  });

  tearDown(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = null;
    BackupService.testBackupDirectory = null;
    await dir.delete(recursive: true);
  });

  Future<void> switchToEmptyDevice() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = p.join(dir.path, 'recepteur.db');
    useMemoryKeyStore();
  }

  test('les données arrivent sur un appareil ayant une autre clé locale', () async {
    final sender = await WifiTransferSender.start();
    addTearDown(sender.stop);
    await switchToEmptyDevice();
    expect(await DatabaseService.instance.getTransactions(), isEmpty);

    final result = await WifiTransfer.receive(
      address: '127.0.0.1:${sender.port}',
      code: WifiTransfer.displayCode(sender.code).toLowerCase(),
    );

    expect(result.success, isTrue);
    expect(await sender.done, isTrue);
    final received = (await DatabaseService.instance.getTransactions()).single;
    expect(received.description, 'depuis le Mac');
    expect(received.amountCents, 1234);
  });

  test('les règles de catégorisation apprises suivent les données, sans doublon', () async {
    await DatabaseService.instance.insertCategoryRule(const TransactionRule(
        keywords: ['boulangerie'], category: 'Alimentation', priority: 100));
    final json = await BackupService.createBackupJson(encrypt: false);
    await switchToEmptyDevice();

    expect((await BackupService.restoreFromJsonDetailed(json)).success, isTrue);
    await BackupService.restoreFromJsonDetailed(json);

    final rules = await DatabaseService.instance.getCategoryRules();
    expect(rules.single.keywords, ['boulangerie']);
    expect(rules.single.category, 'Alimentation');
  });

  test('les plafonds semaine et année suivent les données', () async {
    await DatabaseService.instance.setPeriodBudget('Courses', BudgetPeriod.weekly, 8000);
    await DatabaseService.instance.setPeriodBudget('Loisirs', BudgetPeriod.yearly, 150000);
    final json = await BackupService.createBackupJson(encrypt: false);
    await switchToEmptyDevice();

    expect((await BackupService.restoreFromJsonDetailed(json)).success, isTrue);

    final restored = await DatabaseService.instance.getPeriodBudgets();
    expect(
      {for (final b in restored) '${b.category}|${b.period.name}|${b.amountCents}'},
      {'Courses|weekly|8000', 'Loisirs|yearly|150000'},
    );
  });

  test('un mauvais code ne reçoit rien', () async {
    final sender = await WifiTransferSender.start();
    addTearDown(sender.stop);
    await switchToEmptyDevice();

    await expectLater(
      WifiTransfer.receive(address: '127.0.0.1:${sender.port}', code: 'AAAA-AAAA-AAAA-AAAA'),
      throwsA(isA<WifiTransferException>()),
    );
    expect(await DatabaseService.instance.getTransactions(), isEmpty);
  });

  test('après 5 mauvais codes, même le bon est refusé', () async {
    final sender = await WifiTransferSender.start();
    addTearDown(sender.stop);
    final address = '127.0.0.1:${sender.port}';
    for (var i = 0; i < WifiTransferSender.maxFailures; i++) {
      await expectLater(
        WifiTransfer.receive(address: address, code: 'AAAA-AAAA-AAAA-AAAA'),
        throwsA(isA<WifiTransferException>()),
      );
    }
    expect(await sender.done, isFalse);
    await expectLater(
      WifiTransfer.receive(address: address, code: sender.code),
      throwsA(isA<WifiTransferException>()),
    );
  });

  test('un envoi ne sert qu’une fois', () async {
    final sender = await WifiTransferSender.start();
    addTearDown(sender.stop);
    final address = '127.0.0.1:${sender.port}';
    await switchToEmptyDevice();

    await WifiTransfer.receive(address: address, code: sender.code);
    await expectLater(
      WifiTransfer.receive(address: address, code: sender.code),
      throwsA(isA<WifiTransferException>()),
    );
  });

  test('l’envoi expire', () async {
    final sender =
        await WifiTransferSender.start(timeout: const Duration(milliseconds: 100));
    expect(await sender.done.timeout(const Duration(seconds: 5)), isFalse);
  });

  test('une adresse hors réseau local est refusée avant toute connexion', () async {
    await expectLater(
      WifiTransfer.receive(address: '8.8.8.8:80', code: 'AAAA'),
      throwsA(isA<WifiTransferException>()),
    );
    await expectLater(
      WifiTransfer.receive(address: 'exemple.com:80', code: 'AAAA'),
      throwsA(isA<WifiTransferException>()),
    );
  });
}
