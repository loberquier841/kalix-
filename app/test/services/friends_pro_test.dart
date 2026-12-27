import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;
import 'package:kalix/models/transaction.dart';
import 'package:kalix/models/wallet_card.dart';
import 'package:kalix/services/backup_service.dart';
import 'package:kalix/services/budget_rule.dart';
import 'package:kalix/services/trips_service.dart';
import 'package:kalix/services/friends_service.dart';
import 'package:kalix/services/notification_service.dart';
import 'package:kalix/services/pro_report.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/memory_key_store.dart';

SharedExpense e(String id, int cents, String by, List<String> with_,
        {DateTime? remind}) =>
    SharedExpense(
        id: id,
        label: id,
        amountCents: cents,
        paidBy: by,
        participants: with_,
        date: DateTime(2026, 12, 1),
        remindOn: remind);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('trois personnes : qui doit combien à qui, au centime', () {
    final transfers = settleUp([
      e('resto', 9000, 'Ana', ['Ana', 'Bo', 'Cy']),
      e('taxi', 1000, 'Bo', ['Ana', 'Bo', 'Cy']),
    ]);
    expect(transfers.map((t) => '${t.from}>${t.to}:${t.cents}'),
        ['Cy>Ana:3333', 'Bo>Ana:2333']);
    // Une fois réglé, plus personne ne doit rien.
    expect(
        settleUp([
          e('a', 1000, 'Ana', ['Ana', 'Bo']),
          e('r', 500, 'Bo', ['Ana']),
        ]),
        isEmpty);
  });

  test('rappel à la date choisie, jamais avant', () {
    final list = [
      e('x', 1000, 'Ana', ['Ana', 'Bo'], remind: DateTime(2026, 12, 8))
    ];
    expect(
        NotificationRules.checkFriends(
            expenses: list, now: DateTime(2026, 12, 7)),
        isEmpty);
    expect(
        NotificationRules.checkFriends(
            expenses: list, now: DateTime(2026, 12, 9)),
        hasLength(1));
  });

  test('liste gardée chiffrée et propre à chaque profil', () async {
    SharedPreferences.setMockInitialValues({});
    useMemoryKeyStore();
    await FriendsService.save([e('secret', 1000, 'Ana', ['Bo'])],
        userId: 'a');
    final raw = (await SharedPreferences.getInstance())
        .getString('kalix_friends_a')!;
    expect(raw, isNot(contains('Ana')));
    expect((await FriendsService.load(userId: 'a')).single.label, 'secret');
    expect(await FriendsService.load(userId: 'b'), isEmpty);
  });

  test('pro : cinq dépenses, total par catégorie, TVA et export', () {
    var n = 0;
    Transaction t(String cat, int cents, List<String> tags,
            [TransactionType type = TransactionType.expense]) =>
        Transaction(
            id: '${n++}',
            amountCents: cents,
            category: cat,
            description: '=formule',
            date: DateTime(2026, 3, 1),
            type: type,
            tags: tags);
    final report = proReport([
      t('Matériel', 12000, ['pro', 'tva:20']),
      t('Matériel', 6000, ['déductible']),
      t('Repas', 1100, ['pro', 'TVA: 10 %']),
      t('Repas', 900, ['pro']),
      t('Train', 5000, ['deductible']),
      t('Courses', 4000, []),
      t('Vente', 24000, ['pro', 'tva:20'], TransactionType.income),
    ], 2026);
    expect(report.byCategory,
        {'Matériel': 18000, 'Repas': 2000, 'Train': 5000});
    expect(report.totalCents, 25000);
    expect(report.vatPaidCents, 2100);
    expect(report.vatCollectedCents, 4000);
    final csv = proCsv(report);
    expect(csv.split('\r\n'), hasLength(7));
    expect(csv, contains('"\'=formule"'));
  });

  test('50/30/20 : enveloppes et dépenses du mois', () {
    Transaction t(String cat, int cents, [int month = 3]) => Transaction(
        id: '$cat$cents',
        amountCents: cents,
        category: cat,
        description: '',
        date: DateTime(2026, month, 2),
        type: TransactionType.expense);
    final r = rule503020(
        200001,
        [t('Logement', 70000), t('Loisirs', 5000), t('Courses', 100, 2)],
        DateTime(2026, 3));
    expect([r.needsTarget, r.wantsTarget, r.savingsTarget],
        [100000, 60000, 40001]);
    expect([r.needsSpent, r.wantsSpent], [70000, 5000]);
  });

  test('voyage : seules les dépenses étiquetées, reste par jour', () {
    final trip = Trip('Rome', 30000, DateTime(2026, 4, 3));
    final spend = [
      Transaction(
          id: '1',
          amountCents: 6000,
          category: 'Loisirs',
          description: '',
          date: DateTime(2026, 4, 1),
          type: TransactionType.expense,
          tags: const ['rome']),
    ];
    expect(trip.spent(spend), 6000);
    expect(trip.perDay(spend, DateTime(2026, 4, 1, 20)), 8000);
    expect(trip.perDay(spend, DateTime(2026, 4, 9)), 0);
  });

  test('le cashback survit à l’enregistrement', () {
    final card = WalletCard(
        id: 'c',
        title: 'Magasin',
        kind: WalletCardKind.loyalty,
        identifier: '1',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
        cashbackCents: 250);
    expect(WalletCard.fromJson(card.toJson()).cashbackCents, 250);
  });

  test('sauvegarde : les listes entre amis et voyages reviennent', () async {
    final dir = Directory.systemTemp.createTempSync('kalix_lists_');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => dir.path);
    CryptoService.useKeyStore(MemoryKeyStore());
    DatabaseService.testDatabasePath = '${dir.path}/lists.db';
    await DatabaseService.resetAndDeleteTestDatabase();

    await FriendsService.save([e('resto', 900, 'Ana', ['Bo'])]);
    await TripsService.save([Trip('Rome', 1000, DateTime(2026, 4, 3))]);
    final json = await BackupService.createBackupJson(encrypt: false);
    await FriendsService.save([]);
    await TripsService.save([]);
    final result = await BackupService.restoreFromJsonDetailed(json);
    expect(result.success, isTrue, reason: result.errorMessage);
    expect((await FriendsService.load()).single.label, 'resto');
    expect((await TripsService.load()).single.name, 'Rome');
  });
}
