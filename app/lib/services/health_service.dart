/// Diagnostic de santé global et d'intégrité de KALIX.
library;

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

  const HealthCheckReport({
    required this.databaseOk,
    required this.databaseMessage,
    required this.totalTransactions,
    required this.totalAccounts,
    required this.totalBackups,
    required this.storageHealthy,
    required this.checkedAt,
  });

  bool get allGood => databaseOk && storageHealthy;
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
    } catch (e) {
      dbOk = false;
      dbMsg = 'Erreur d’accès base : $e';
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
    );
  }
}
