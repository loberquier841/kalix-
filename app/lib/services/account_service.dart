/// Service des comptes financiers locaux.
///
/// Toutes les opérations passent par [DatabaseService] : la base SQLite reste
/// la source de vérité. Les montants sont des centimes entiers et aucune
/// connexion réseau n'est effectuée.
library;

import '../models/account.dart';
import '../models/transaction.dart';
import 'app_scope.dart';
import 'database_service.dart';

class AccountException implements Exception {
  final String code;
  final String message;

  const AccountException(this.code, this.message);

  @override
  String toString() => message;
}

class AccountService {
  AccountService._();

  static DatabaseService get _db => DatabaseService.instance;

  /// Identifiant du compte implicite créé pour les transactions historiques.
  static const String defaultAccountId = 'default';

  static String newId() => 'acc_${DateTime.now().microsecondsSinceEpoch}';

  static Future<List<Account>> getAccounts({
    bool includeArchived = false,
    String? userId,
  }) {
    return _db.getAccounts(
      includeArchived: includeArchived,
      userId: userId ?? AppScope.activeUserId,
    );
  }

  static Future<Account?> getAccount(String id, {String? userId}) {
    return _db.getAccount(id, userId: userId ?? AppScope.activeUserId);
  }

  static Future<Account> create({
    required String name,
    required AccountType type,
    String currency = 'EUR',
    int initialBalanceCents = 0,
    String notes = '',
    String? userId,
  }) async {
    final cleanName = _validName(name);
    final cleanCurrency = _validCurrency(currency);
    final now = DateTime.now();
    final account = Account(
      id: newId(),
      name: cleanName,
      type: type,
      currency: cleanCurrency,
      initialBalanceCents: initialBalanceCents,
      notes: notes.trim(),
      createdAt: now,
      updatedAt: now,
    );
    await _db.insertAccount(account, userId: userId ?? AppScope.activeUserId);
    return account;
  }

  static Future<bool> update(Account account, {String? userId}) async {
    final clean = account.copyWith(
      name: _validName(account.name),
      currency: _validCurrency(account.currency),
      notes: account.notes.trim(),
      updatedAt: DateTime.now(),
    );
    return _db.updateAccount(clean, userId: userId ?? AppScope.activeUserId);
  }

  static Future<bool> archive(String id, {String? userId}) {
    return _db.archiveAccount(id, userId: userId ?? AppScope.activeUserId);
  }

  static Future<bool> restore(String id, {String? userId}) {
    return _db.restoreAccount(id, userId: userId ?? AppScope.activeUserId);
  }

  static Future<List<AccountBalance>> getBalances({
    bool includeArchived = false,
    String? userId,
  }) {
    return _db.getAccountBalances(
      includeArchived: includeArchived,
      userId: userId ?? AppScope.activeUserId,
    );
  }

  static Future<AccountBalance?> getBalance(String accountId, {String? userId}) {
    return _db.getAccountBalance(accountId,
        userId: userId ?? AppScope.activeUserId);
  }

  /// Total des soldes par devise. Aucune conversion hors ligne n'est inventée :
  /// des devises différentes restent dans des lignes distinctes.
  static Future<Map<String, int>> totalsByCurrency({
    bool includeArchived = false,
    String? userId,
  }) async {
    final balances =
        await getBalances(includeArchived: includeArchived, userId: userId);
    final totals = <String, int>{};
    for (final balance in balances) {
      totals[balance.account.currency] =
          (totals[balance.account.currency] ?? 0) + balance.balanceCents;
    }
    return totals;
  }

  static Future<List<Transaction>> transactionsFor(
    String accountId, {
    bool includeDeleted = false,
    String? userId,
  }) {
    return _db.getTransactions(
      includeDeleted: includeDeleted,
      userId: userId ?? AppScope.activeUserId,
      accountId: accountId,
    );
  }

  static Future<bool> setReconciled(String transactionId, bool reconciled,
      {String? userId}) {
    return _db.setTransactionReconciled(transactionId, reconciled,
        userId: userId ?? AppScope.activeUserId);
  }

  static Future<List<AccountBalancePoint>> history(
    String accountId, {
    int months = 6,
    DateTime? now,
    String? userId,
  }) {
    return _db.getAccountBalanceHistory(accountId,
        months: months, now: now, userId: userId ?? AppScope.activeUserId);
  }

  static String _validName(String value) {
    final clean = value.trim();
    if (clean.isEmpty) {
      throw const AccountException(
          'ACCOUNT_NAME_REQUIRED', 'Le nom du compte est obligatoire.');
    }
    if (clean.length > 80) {
      throw const AccountException(
          'ACCOUNT_NAME_TOO_LONG', 'Le nom du compte est trop long (80 caractères max).');
    }
    return clean;
  }

  static String _validCurrency(String value) {
    final clean = value.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(clean)) {
      throw const AccountException(
          'ACCOUNT_CURRENCY_INVALID', 'Code devise invalide (ISO 4217, ex. EUR).');
    }
    return clean;
  }
}
