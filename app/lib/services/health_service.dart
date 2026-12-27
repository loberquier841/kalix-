/// Diagnostic de santé global et d'intégrité de KALIX.
library;

import '../models/banking/bank_connection.dart';
import '../models/transaction.dart';
import 'package:flutter/foundation.dart';
import 'app_scope.dart';
import 'database_service.dart';
import 'backup_service.dart';

@immutable
class HealthCheckReport {
  final bool databaseOk;
  final String databaseMessage;
  final int totalTransactions;
  final int totalAccounts;
  final int totalBackups;
  final bool storageHealthy;
  final DateTime checkedAt;

  /// Incohérences trouvées dans les données (liste vide si tout va bien).
  final List<String> issues;

  const HealthCheckReport({
    required this.databaseOk,
    required this.databaseMessage,
    required this.totalTransactions,
    required this.totalAccounts,
    required this.totalBackups,
    required this.storageHealthy,
    required this.checkedAt,
    this.issues = const [],
  });

  bool get allGood => databaseOk && storageHealthy && issues.isEmpty;
}

class HealthService {
  HealthService._();
  static final HealthService instance = HealthService._();

  Future<HealthCheckReport> checkHealth({String? userId}) async {
    userId ??= AppScope.activeUserId;
    bool dbOk = false;
    String dbMsg = 'Non vérifiée';
    int txCount = 0;
    int accCount = 0;
    int backupCount = 0;
    final issues = <String>[];

    try {
      final db = await DatabaseService.instance.database;
      final check = await db.rawQuery('PRAGMA quick_check');
      if (check.isNotEmpty && check.first.values.first == 'ok') {
        dbOk = true;
        dbMsg = 'Base de données SQLite intègre (PRAGMA quick_check: ok)';
      } else {
        dbMsg = 'Avertissement intégrité : ${check.toString()}';
      }

      final txs = await DatabaseService.instance.getTransactions(userId: userId);
      txCount = txs.length;

      final accs = await DatabaseService.instance.getAccounts(userId: userId);
      accCount = accs.length;

      final known = {for (final a in accs) a.id, 'default'};
      final orphans =
          txs.where((t) => !known.contains(t.accountId)).length;
      if (orphans > 0) {
        issues.add('$orphans opération(s) rattachée(s) à un compte disparu.');
      }
      final transfers = txs
          .where((t) =>
              t.type == TransactionType.transfer &&
              (t.transferAccountId == null ||
                  !known.contains(t.transferAccountId) ||
                  t.transferAccountId == t.accountId))
          .length;
      if (transfers > 0) {
        issues.add('$transfers transfert(s) sans compte destinataire valide.');
      }
      final ids = {for (final t in txs) t.id};
      final lostRefunds = txs
          .where((t) => t.refundOf != null && !ids.contains(t.refundOf))
          .length;
      if (lostRefunds > 0) {
        issues.add('$lostRefunds remboursement(s) sans dépense d’origine.');
      }
    } catch (e) {
      dbOk = false;
      dbMsg = 'Erreur d’accès base : $e';
    }

    try {
      final now = DateTime.now();
      for (final c in await DatabaseService.instance
          .getBankConnections(userId: userId)) {
        if (c.status == BankConnectionStatus.error) {
          issues.add('Une connexion bancaire est en erreur : ouvre la page Banque.');
        } else if (c.isConnected && c.renewalDueAt(now)) {
          issues.add('Un accord bancaire est à renouveler.');
        }
      }
    } catch (_) {
      // La banque est facultative : son absence n'est pas une anomalie.
    }

    try {
      final backups = await BackupService.listBackupFiles();
      backupCount = backups.length;
    } catch (_) {}

    return HealthCheckReport(
      databaseOk: dbOk,
      databaseMessage: dbMsg,
      totalTransactions: txCount,
      totalAccounts: accCount,
      totalBackups: backupCount,
      storageHealthy: true,
      checkedAt: DateTime.now(),
      issues: issues,
    );
  }
}
