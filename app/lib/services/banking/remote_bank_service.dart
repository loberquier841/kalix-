/// Orchestration locale d'une connexion bancaire distante optionnelle.
///
/// Le service Flutter ne conserve aucun secret GoCardless : il parle au
/// connecteur autohébergé décrit dans `connector/README.md`. Les jetons et les
/// secrets du fournisseur restent dans la mémoire du processus du connecteur.
/// Ici ne sont persistés que des identifiants opaques de session/requisition et
/// les opérations que la personne choisit explicitement d'importer.
library;

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/banking/bank_connection.dart';
import '../../models/banking/bank_transaction.dart';
import '../database_service.dart';
import 'remote_bank_connector.dart';

class RemoteBankServiceException implements Exception {
  final String code;
  final String message;

  const RemoteBankServiceException(this.code, this.message);

  @override
  String toString() => message;
}

class BankAccountOverview {
  final BankAccountSnapshot details;
  final List<BankBalanceSnapshot> balances;

  const BankAccountOverview({required this.details, required this.balances});

  BankBalanceSnapshot? get primaryBalance {
    for (final type in const [
      'closingBooked',
      'interimBooked',
      'expected',
      'closingAvailable',
    ]) {
      for (final balance in balances) {
        if (balance.balanceType == type) return balance;
      }
    }
    return balances.isEmpty ? null : balances.first;
  }
}

class BankImportResult {
  final int imported;
  final int duplicates;
  final List<String> errors;

  const BankImportResult({
    required this.imported,
    required this.duplicates,
    this.errors = const [],
  });
}

/// Service utilisé par l'interface. Toutes les méthodes réseau sont injectables
/// via [RemoteBankConnector] pour permettre des tests sans banque réelle.
class RemoteBankService {
  static const String providerId = 'gocardless';

  final RemoteBankConnector connector;
  final DatabaseService _db;
  final SharedPreferences prefs;
  final http.Client? ownedClient;

  RemoteBankService({
    required this.connector,
    required this.prefs,
    DatabaseService? database,
    this.ownedClient,
  }) : _db = database ?? DatabaseService.instance;

  /// Valide puis enregistre l'URL et construit immédiatement le service.
  static Future<RemoteBankService> configureAndCreate({
    required String url,
    http.Client? client,
    DatabaseService? database,
    SharedPreferences? prefs,
  }) async {
    final error = BankConnectorSettings.validateBaseUrl(url);
    if (error != null) {
      throw RemoteBankServiceException('INVALID_CONNECTOR_URL', error);
    }
    final preferences = prefs ?? await SharedPreferences.getInstance();
    await BankConnectorSettings(preferences).setBaseUrl(url);
    return create(
      client: client,
      database: database,
      prefs: preferences,
    );
  }

  /// Construit le service depuis l'URL configurée. Aucune URL par défaut : une
  /// connexion bancaire ne peut jamais démarrer accidentellement.
  static Future<RemoteBankService> create({
    http.Client? client,
    DatabaseService? database,
    SharedPreferences? prefs,
  }) async {
    final preferences = prefs ?? await SharedPreferences.getInstance();
    final settings = BankConnectorSettings(preferences);
    final url = settings.baseUrl;
    if (url == null || url.isEmpty) {
      throw const RemoteBankServiceException(
        'CONNECTOR_NOT_CONFIGURED',
        'Aucun service bancaire distant n’est configuré.',
      );
    }
    final effectiveClient = client ?? http.Client();
    try {
      return RemoteBankService(
        connector: RemoteBankConnector(
          client: effectiveClient,
          baseUrl: url,
        ),
        database: database,
        prefs: preferences,
        ownedClient: client == null ? effectiveClient : null,
      );
    } catch (_) {
      if (client == null) effectiveClient.close();
      rethrow;
    }
  }

  void dispose() => ownedClient?.close();

  /// Vérifie que le service distant est joignable (aucune donnée bancaire
  /// envoyée à cette étape).
  Future<void> checkHealth() async => connector.health();

  String? get configuredUrl => BankConnectorSettings(prefs).baseUrl;

  /// Valide et enregistre l'URL du connecteur. Aucune donnée bancaire n'est
  /// envoyée à cette étape.
  Future<void> configureConnector(String url) async {
    final error = BankConnectorSettings.validateBaseUrl(url);
    if (error != null) {
      throw RemoteBankServiceException('INVALID_CONNECTOR_URL', error);
    }
    await BankConnectorSettings(prefs).setBaseUrl(url);
  }

  Future<void> clearConnector() async {
    await BankConnectorSettings(prefs).setBaseUrl('');
  }

  Future<List<BankInstitutionInfo>> listInstitutions({String country = 'FR'}) =>
      connector.listInstitutions(country: country);

  /// Crée une requisition via le connecteur puis enregistre une fiche locale.
  /// L'autorisation effective se fait dans le navigateur de la personne.
  Future<BankConnection> beginSession({
    required String institutionId,
    String? reference,
  }) async {
    final session = await connector.createSession(
      institutionId: institutionId,
      reference: reference,
    );
    final now = DateTime.now().toUtc();
    final connection = BankConnection(
      id: 'gocardless_${session.sessionId}',
      institutionId: institutionId,
      providerId: providerId,
      externalAccountId: session.accounts.isEmpty
          ? ''
          : session.accounts.first,
      status: BankConnectionStatus.pending,
      settings: _sessionSettings(session),
      createdAt: now,
      updatedAt: now,
    );
    await _db.insertBankConnection(connection);
    await BankConnectorSettings(prefs).setLastSessionId(session.sessionId);
    return connection;
  }

  Map<String, dynamic> _sessionSettings(BankSessionInfo session) => {
        'sessionId': session.sessionId,
        'requisitionId': session.requisitionId,
        'status': session.status,
        'link': session.link ?? '',
        'expiresAt': session.expiresAt?.toIso8601String() ?? '',
        'accountIds': session.accounts,
      };

  Future<List<BankConnection>> getConnections() => _db.getBankConnections();

  /// Mémorise durablement le compte local associé à cette connexion, pour ne
  /// plus redemander le choix à chaque synchronisation.
  Future<BankConnection> linkAccount({
    required String connectionId,
    required String accountId,
  }) async {
    final connection = await _findConnection(connectionId);
    final updated = connection.copyWith(
      settings: {...connection.settings, 'linkedAccountId': accountId},
      updatedAt: DateTime.now().toUtc(),
    );
    await _db.updateBankConnection(updated);
    return updated;
  }

  static BankConnectionStatus _mapStatus(String raw) {
    switch (raw) {
      case 'LN':
        return BankConnectionStatus.connected;
      case 'EX':
      case 'SU':
      case 'RJ':
      case 'UA':
        return BankConnectionStatus.error;
      default:
        return BankConnectionStatus.pending;
    }
  }

  /// Interroge à nouveau la requisition après le retour depuis le navigateur.
  Future<BankConnection> refreshSession(String connectionId) async {
    final connection = await _findConnection(connectionId);
    final sessionId = connection.settings['sessionId'] as String?;
    if (sessionId == null || sessionId.isEmpty) {
      throw const RemoteBankServiceException(
        'MISSING_SESSION',
        'Session bancaire introuvable. Recommencez la connexion.',
      );
    }
    final session = await connector.getSession(sessionId);
    final accounts = session.accounts.isNotEmpty
        ? session.accounts
        : connection.settings['accountIds'] is List
            ? (connection.settings['accountIds'] as List)
                .map((e) => '$e')
                .where((e) => e.isNotEmpty)
                .toList()
            : <String>[];
    final now = DateTime.now().toUtc();
    final updated = connection.copyWith(
      status: _mapStatus(session.status),
      settings: {
        ..._sessionSettings(session),
        'accountIds': accounts,
      },
      externalAccountId: connection.externalAccountId.isEmpty && accounts.isNotEmpty
          ? accounts.first
          : null,
      lastError: session.status == 'EX'
          ? 'L’autorisation bancaire a expiré.'
          : session.status == 'SU'
              ? 'La connexion bancaire est suspendue.'
              : session.status == 'RJ' || session.status == 'UA'
                  ? 'L’autorisation bancaire a été refusée ou est invalide.'
                  : null,
      lastSyncAt: now,
      updatedAt: now,
    );
    await _db.updateBankConnection(updated);
    return updated;
  }

  Future<BankConnection> _findConnection(String connectionId) async {
    final connections = await _db.getBankConnections();
    for (final connection in connections) {
      if (connection.id == connectionId) return connection;
    }
    throw const RemoteBankServiceException(
      'CONNECTION_NOT_FOUND',
      'Connexion bancaire introuvable.',
    );
  }

  /// Détails et soldes d'un compte, affichés sans modifier le budget local.
  Future<BankAccountOverview> getOverview(String accountId) async {
    final details = await connector.getAccountDetails(accountId);
    final balances = await connector.getAccountBalances(accountId);
    return BankAccountOverview(details: details, balances: balances);
  }

  /// Importe les opérations dans le relevé bancaire local (jamais dans les
  /// transactions budgétaires). Les doublons sont détectés par empreinte stable.
  Future<BankImportResult> importTransactions({
    required String connectionId,
    required String localAccountId,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    final connection = await _findConnection(connectionId);
    final remoteAccountId = connection.externalAccountId.isNotEmpty
        ? connection.externalAccountId
        : connection.settings['accountIds'] is List &&
                (connection.settings['accountIds'] as List).isNotEmpty
            ? '${(connection.settings['accountIds'] as List).first}'
            : '';
    if (remoteAccountId.isEmpty) {
      throw const RemoteBankServiceException(
        'NO_REMOTE_ACCOUNT',
        'Aucun compte bancaire disponible pour cette connexion.',
      );
    }

    final snapshots = await connector.getAccountTransactions(
      accountId: remoteAccountId,
      dateFrom: dateFrom,
      dateTo: dateTo,
    );
    final existing = await _db.getBankTransactionFingerprints(
      accountId: localAccountId,
    );
    final seen = <String>{};
    var imported = 0;
    var duplicates = 0;
    final errors = <String>[];
    final now = DateTime.now().toUtc();

    for (final snapshot in snapshots) {
      final fingerprint = BankTransaction.computeFingerprint(
        date: snapshot.date,
        amountCents: snapshot.amountCents,
        label: snapshot.label,
      );
      if (!seen.add(fingerprint) || existing.containsKey(fingerprint)) {
        // Catalogue KALIX-F03551–03600 : une opération déjà importée en
        // « en attente » doit passer à « comptabilisée » une fois la banque
        // décidée, pas rester figée indéfiniment sous prétexte que son
        // empreinte existe déjà.
        final existingId = existing[fingerprint];
        if (existingId != null && !snapshot.isPending) {
          final current = await _db.getBankTransaction(existingId);
          if (current != null && current.status == BankTransactionStatus.pending) {
            await _db.updateBankTransaction(
              current.copyWith(status: BankTransactionStatus.cleared),
            );
          }
        }
        duplicates++;
        continue;
      }
      final type = snapshot.amountCents < 0
          ? BankTransactionType.expense
          : BankTransactionType.income;
      final status = snapshot.isPending
          ? BankTransactionStatus.pending
          : BankTransactionStatus.cleared;
      final transaction = BankTransaction(
        id: 'gocardless_${fingerprint.replaceAll('|', '_')}',
        accountId: localAccountId,
        institutionId: connection.institutionId,
        transactionDate: snapshot.date,
        bookingDate: snapshot.bookingDate,
        amountCents: snapshot.amountCents,
        currency: snapshot.currency,
        label: snapshot.label,
        originalLabel: snapshot.remittance,
        type: type,
        status: status,
        source: BankTransactionSource.provider,
        reference: snapshot.providerId,
        fingerprint: fingerprint,
        createdAt: now,
        updatedAt: now,
      );
      try {
        await _db.insertBankTransaction(transaction);
        existing[fingerprint] = transaction.id;
        imported++;
      } catch (error) {
        errors.add('Opération du ${_formatDate(snapshot.date)} : $error');
      }
    }

    final updated = connection.copyWith(
      lastSyncAt: DateTime.now().toUtc(),
      updatedAt: DateTime.now().toUtc(),
    );
    await _db.updateBankConnection(updated);
    return BankImportResult(
      imported: imported,
      duplicates: duplicates,
      errors: List.unmodifiable(errors),
    );
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  /// Révoque la requisition côté fournisseur puis supprime la fiche locale.
  /// Les opérations déjà importées restent en place sauf [deleteImportedData].
  Future<int> disconnect({
    required String connectionId,
    bool deleteImportedData = false,
  }) async {
    final connection = await _findConnection(connectionId);
    final sessionId = connection.settings['sessionId'] as String?;
    if (sessionId != null && sessionId.isNotEmpty) {
      try {
        await connector.deleteSession(sessionId);
      } on BankConnectorException catch (error) {
        if (error.statusCode != 404) rethrow;
      }
    }
    await _db.deleteBankConnection(connectionId);
    final lastSession = BankConnectorSettings(prefs).lastSessionId;
    if (lastSession == sessionId) {
      await BankConnectorSettings(prefs).clearSession();
    }
    if (!deleteImportedData) return 0;
    return _db.purgeProviderBankTransactions(
      institutionId: connection.institutionId,
    );
  }
}
