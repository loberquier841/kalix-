/// La banque se met à jour toute seule : nouvelles opérations importées,
/// rapprochées des saisies à la main ou ajoutées, sans rien valider.
library;

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/account.dart';
import '../../models/banking/bank_connection.dart';
import '../../models/banking/bank_transaction.dart';
import '../../models/transaction.dart';
import '../app_scope.dart';
import '../database_service.dart';
import '../kalix_cloud_service.dart';
import 'kalix_bank.dart';
import 'reconciliation.dart';
import 'remote_bank_service.dart';

class BankAutoSync {
  static const _lastKey = 'kalix_bank_auto_last';
  static const interval = Duration(hours: 4);
  static bool _running = false;

  /// Nombre d'opérations ajoutées. Silencieux : hors ligne, non connecté ou
  /// banque non activée, rien ne change.
  static Future<int> runIfDue(KalixCloudService cloud,
      {DateTime? now, RemoteBankService? service, bool force = false}) async {
    // Les fiches bancaires appartiennent au profil principal.
    if (_running || AppScope.activeUserId != 'primary') return 0;
    if (service == null && cloud.session == null) return 0;
    final time = now ?? DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    final last = DateTime.tryParse(prefs.getString(_lastKey) ?? '');
    if (!force && last != null && time.difference(last) < interval) return 0;
    _running = true;
    final bank = service ?? await KalixBank.service(cloud, prefs: prefs);
    try {
      var added = 0;
      var reached = false;
      for (final connection in await bank.getConnections()) {
        try {
          final n = await _sync(bank, connection, time);
          // Une connexion encore en attente sera revue dès la prochaine fois.
          if (n != null) {
            added += n;
            reached = true;
          }
        } catch (_) {
          // Une banque en panne n'empêche pas les autres.
        }
      }
      if (reached) await prefs.setString(_lastKey, time.toIso8601String());
      return added;
    } finally {
      if (service == null) bank.dispose();
      _running = false;
    }
  }

  /// `null` tant que la banque n'est pas connectée.
  static Future<int?> _sync(
      RemoteBankService bank, BankConnection found, DateTime now) async {
    var connection = await bank.refreshSession(found.id);
    if (!connection.isConnected) return null;
    final taken = await bank.takenAccounts(connection.id);
    final remotes = <String>{
      if (connection.externalAccountId.isNotEmpty) connection.externalAccountId,
      for (final a in connection.settings['accountIds'] as List? ?? const [])
        '$a',
    }.difference(taken);
    if (remotes.isEmpty) return null;
    final last = DateTime.tryParse(
        (connection.settings['history'] as List?)?.lastOrNull?['at']
                as String? ??
            '');
    var added = 0, failed = 0;
    for (final remote in remotes) {
      try {
        added += await _syncAccount(bank, connection.id, remote, last, now);
      } catch (_) {
        // Un compte en panne n'empêche pas les autres.
        failed++;
      }
    }
    return failed == remotes.length ? null : added;
  }

  static Future<int> _syncAccount(RemoteBankService bank, String connectionId,
      String remote, DateTime? last, DateTime now) async {
    final db = DatabaseService.instance;
    var connection = (await bank.getConnections())
        .firstWhere((c) => c.id == connectionId);
    final accounts = await db.getAccountBalances(userId: 'primary');
    var accountId = connection.accountLinks[remote];
    final create = !accounts.any((b) => b.account.id == accountId);
    Account? account;
    int? bankBalance;
    if (create) {
      final overview = await bank.getOverview(remote);
      bankBalance = overview.primaryBalance?.amountCents;
      final at = now.toUtc();
      account = Account(
        id: remote == connection.externalAccountId
            ? 'bank_${connection.id}'
            : 'bank_${connection.id}_$remote',
        name: overview.details.name ??
            overview.details.displayName ??
            'Compte bancaire',
        type: AccountType.checking,
        currency: overview.details.currency ?? 'EUR',
        initialBalanceCents: 0,
        createdAt: at,
        updatedAt: at,
      );
      await db.insertAccount(account, userId: 'primary');
      accountId = account.id;
      connection = await bank.linkRemoteAccount(
          connectionId: connection.id,
          remoteAccountId: remote,
          accountId: accountId);
    }
    await bank.importTransactions(
      connectionId: connection.id,
      localAccountId: accountId!,
      remoteAccount: remote,
      // Une semaine de recouvrement : les doublons sont écartés.
      dateFrom: ((create ? null : last) ??
              now.subtract(const Duration(days: 83)))
          .subtract(const Duration(days: 7)),
    );

    final rows = await db.getBankTransactions(accountId: accountId);
    final entries = await db.getTransactions(userId: 'primary');
    final linked = {
      for (final r in await db.getBankTransactions())
        if (r.linkedTransactionId != null) r.linkedTransactionId!,
    };
    var added = 0, total = 0;
    for (final row in rows) {
      if (row.linkedTransactionId != null ||
          row.status != BankTransactionStatus.cleared) {
        continue;
      }
      var match = matchingEntry(row, entries, alreadyLinked: linked);
      if (match == null) {
        match = Transaction(
          id: 'bk_${row.id}',
          amountCents: row.absoluteAmountCents,
          category: row.category.isNotEmpty ? row.category : 'Non classée',
          description: row.label,
          date: row.transactionDate,
          type: row.type.budgetType,
          accountId: row.accountId,
          isReconciled: true,
        );
        await db.insertTransaction(match, userId: 'primary');
        added++;
        total += row.amountCents;
      }
      linked.add(match.id);
      await db.updateBankTransaction(row.copyWith(
        status: BankTransactionStatus.reconciled,
        linkedTransactionId: match.id,
      ));
    }
    // Compte neuf : son solde de départ est réglé pour égaler celui de la banque.
    if (account != null && bankBalance != null) {
      await db.updateAccount(
          account.copyWith(initialBalanceCents: bankBalance - total),
          userId: 'primary');
    }
    return added;
  }
}
