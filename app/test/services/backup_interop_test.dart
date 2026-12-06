import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/backup_service.dart';
import 'package:kalix/models/backup_models.dart';

/// Vérifie qu'une sauvegarde produite par le Core TypeScript (Web, Electron,
/// Capacitor) est lisible et restaurable par l'application Flutter.
///
/// La fixture est générée par `packages/core/src/backup/portable.test.ts` et
/// partagée entre les deux piles. Elle contient 4 transactions (dont une
/// supprimée), 2 budgets, 1 objectif, 2 catégories, chiffrées en
/// PBKDF2-HMAC-SHA256 + AES-256-GCM.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('restaure une sauvegarde portable exportée par le Core TypeScript', () async {
    final file = File('test/fixtures/backup/portable-backup.json');
    expect(file.existsSync(), isTrue, reason: 'Fixture partagée absente: ${file.path}');

    final result = await BackupService.validateBackupJson(
      file.readAsStringSync(),
      passphrase: 'tena-parity-2026',
    );

    expect(result.isValid, isTrue, reason: result.reason);
    final summary = result.summary!;
    expect(summary.encrypted, isTrue);
    expect(summary.encryptionMode, BackupEncryptionMode.portablePassphrase);
    expect(summary.transactionCount, 4);
    expect(summary.budgetCount, 2);
    expect(summary.goalCount, 1);
    expect(summary.categoryCount, 2);
    expect(summary.data.transactions.first['amountCents'], 4250);
    expect(summary.data.transactions.first['signedAmountCents'], -4250);
    expect(summary.data.transactions.first['type'], 'expense');
    expect(summary.data.goals.first['targetCents'], 200000);
    expect(summary.data.goals.first['savedCents'], 50000);
    expect(summary.data.budgets['unit'], 'cents');
    expect((summary.data.budgets['categories'] as Map)['food'], 40000);
  });

  test('refuse une phrase de passe incorrecte sur la sauvegarde Core', () async {
    final file = File('test/fixtures/backup/portable-backup.json');
    final result = await BackupService.validateBackupJson(
      file.readAsStringSync(),
      passphrase: 'mauvaise-phrase',
    );
    expect(result.isValid, isFalse);
    expect(result.reason, anyOf('BACKUP_PASSPHRASE_INVALID', 'BACKUP_DECRYPTION_FAILED'));
  });

  test('enveloppe non chiffrée : les centimes restent entiers', () {
    final data = jsonDecode(jsonEncode({
      'transactions': [
        {'id': 't1', 'amountCents': 4250, 'signedAmountCents': -4250, 'description': 'Courses', 'date': '2026-11-02T00:00:00.000Z', 'type': 'expense'},
      ],
      'budgets': {'categories': {'food': 40000}, 'unit': 'cents'},
      'goals': [
        {'id': 'g1', 'name': 'Vacances', 'targetCents': 200000, 'savedCents': 50000},
      ],
    })) as Map<String, dynamic>;
    final parsed = BackupData.fromJson(data);
    // Convention Flutter : magnitude positive + type ; le montant signé du Core
    // est transporté séparément pour un aller-retour sans perte.
    expect(parsed.transactions.single['amountCents'], 4250);
    expect(parsed.transactions.single['signedAmountCents'], -4250);
    expect((parsed.budgets['categories'] as Map)['food'], 40000);
    expect(parsed.goals.single['targetCents'], 200000);
  });
}
