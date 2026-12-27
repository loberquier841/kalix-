/// Modèles partagés du domaine bancaire.
///
/// Ces types sont utilisés à la fois par l'interface [BankProvider] et par les
/// connecteurs concrets (GoCardless, Powens…). Aucun secret bancaire n'y est
/// stocké : il s'agit de données publiques ou d'identifiants de session opaques.
library;

import 'dart:convert';
import 'dart:io' show HttpException, SocketException;

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Identifiants techniques des fournisseurs déclarés.
abstract class BankProviderId {
  static const String gocardless = 'gocardless';
  static const String powens = 'powens';
  static const String bridge = 'bridge';
  static const String enableBanking = 'enable_banking';
}

/// Interface abstraite d'un fournisseur de données bancaires.
///
/// KALIX ne se connecte jamais directement à une banque : il délègue à un
/// fournisseur d'agrégation via un connecteur distant que l'utilisateur
/// choisit et configure lui-même. Aucun secret bancaire n'est jamais demandé,
/// saisi, stocké ou transmis par KALIX.
abstract class BankProvider {
  String get providerId;
  String get displayName;
  Set<String> get supportedCountries;
  Set<String> get supportedFeatures;
  Future<void> checkHealth();
  Future<List<BankInstitutionInfo>> listInstitutions({String country = 'FR'});
  Future<BankSessionInfo> createSession({
    required String institutionId,
    String? reference,
  });
  Future<BankSessionInfo> getSession(String sessionId);
  Future<void> deleteSession(String sessionId);
  Future<BankAccountSnapshot> getAccountDetails(String accountId);
  Future<List<BankBalanceSnapshot>> getAccountBalances(String accountId);
  Future<List<BankTransactionSnapshot>> getAccountTransactions({
    required String accountId,
    DateTime? dateFrom,
    DateTime? dateTo,
  });
}

/// Erreur typée renvoyée par un fournisseur bancaire.
class BankProviderException implements Exception {
  final String code;
  final String message;
  final int? statusCode;
  const BankProviderException(this.code, this.message, {this.statusCode});
  @override
  String toString() => 'BankProviderException($code): $message';
}

/// Résultat d'import de transactions bancaires.
class BankImportResult {
  final int imported;
  final int duplicates;
  final List<String> errors;
  const BankImportResult({
    required this.imported,
    required this.duplicates,
    this.errors = const [],
  });
  int get totalProcessed => imported + duplicates + errors.length;
}

/// Empreinte stable d'une opération bancaire (détection de doublons).
class BankFingerprint {
  static String compute({
    required DateTime date,
    required int amountCents,
    required String label,
    bool includeDate = true,
  }) {
    final norm = label.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
    final labelHash = _sha256(norm);
    final datePart = includeDate
        ? '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}'
        : '';
    return 'bt|$datePart|$amountCents|$labelHash';
  }

  static String _sha256(String input) {
    final digest = sha256.convert(utf8.encode(input));
    return digest.toString();
  }
}

/// Établissement bancaire référencé par un fournisseur.
///
/// Informations publiques uniquement (nom, pays, BIC, logo). Aucun identifiant
/// de connexion, code secret ou jeton d'accès.
class BankInstitutionInfo {
  final String id;
  final String name;
  final String countryCode;
  final String? bic;
  final String? logoUrl;
  final List<String> supportedFeatures;

  const BankInstitutionInfo({
    required this.id,
    required this.name,
    this.countryCode = 'FR',
    this.bic,
    this.logoUrl,
    this.supportedFeatures = const [],
  });

  factory BankInstitutionInfo.fromJson(Map<String, dynamic> json) {
    String resolveCountry() {
      final direct = json['countryCode'];
      if (direct != null && '$direct'.isNotEmpty) return '$direct';
      final countries = json['countries'];
      if (countries is List && countries.isNotEmpty) return '${countries.first}';
      return 'FR';
    }

    return BankInstitutionInfo(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? 'Établissement'}',
      countryCode: resolveCountry(),
      bic: json['bic'] as String?,
      logoUrl: json['logo'] as String?,
      supportedFeatures: (json['supportedFeatures'] as List?)
              ?.map((e) => '$e')
              .toList() ??
          const [],
    );
  }
}

/// Session d'autorisation créée auprès d'un fournisseur.
class BankSessionInfo {
  final String sessionId;
  final String requisitionId;
  final String? link;
  final String status;
  final List<String> accounts;
  final DateTime? expiresAt;

  /// Message de la banque quand elle demande une action.
  final String? problem;

  const BankSessionInfo({
    this.problem,
    required this.sessionId,
    required this.requisitionId,
    this.link,
    this.status = 'CR',
    this.accounts = const [],
    this.expiresAt,
  });

  bool get isLinked => status == 'LN' && accounts.isNotEmpty;

  factory BankSessionInfo.fromJson(Map<String, dynamic> json) {
    return BankSessionInfo(
      sessionId: '${json['sessionId'] ?? ''}',
      requisitionId: '${json['requisitionId'] ?? ''}',
      link: json['link'] as String?,
      problem: json['problem'] as String?,
      // « linked » est le mot du connecteur Bridge pour « LN ».
      status: '${json['rawStatus'] ?? json['status'] ?? 'CR'}'
          .toUpperCase()
          .replaceFirst('LINKED', 'LN'),
      accounts: (json['accounts'] as List?)
              ?.map((e) => '$e')
              .where((e) => e.isNotEmpty)
              .toList() ??
          const [],
      expiresAt: json['expiresAt'] == null
          ? null
          : DateTime.tryParse('${json['expiresAt']}'),
    );
  }
}

/// Détails d'un compte distant.
class BankAccountSnapshot {
  final String id;
  final String? currency;
  final String? iban;
  final String? name;
  final String? displayName;
  final String? ownerName;
  final String? product;
  final String? status;

  const BankAccountSnapshot({
    required this.id,
    this.currency,
    this.iban,
    this.name,
    this.displayName,
    this.ownerName,
    this.product,
    this.status,
  });

  String get displayLabel {
    final candidate = displayName ?? name ?? product ?? id;
    return candidate.trim().isEmpty ? id : candidate.trim();
  }

  factory BankAccountSnapshot.fromJson(Map<String, dynamic> json) {
    return BankAccountSnapshot(
      id: '${json['id'] ?? ''}',
      currency: json['currency'] as String?,
      iban: json['iban'] as String?,
      name: json['name'] as String?,
      displayName: json['displayName'] as String?,
      ownerName: json['ownerName'] as String?,
      product: json['product'] as String?,
      status: json['status'] as String?,
    );
  }
}

/// Solde d'un compte distant (montant en centimes entiers).
class BankBalanceSnapshot {
  final String balanceType;
  final int amountCents;
  final String currency;
  final DateTime? referenceDate;

  const BankBalanceSnapshot({
    required this.balanceType,
    required this.amountCents,
    required this.currency,
    this.referenceDate,
  });

  factory BankBalanceSnapshot.fromJson(Map<String, dynamic> json) {
    return BankBalanceSnapshot(
      balanceType: '${json['balanceType'] ?? 'unknown'}',
      amountCents: _readCents(json['amountCents'] ?? json['amount']),
      currency: '${json['currency'] ?? 'EUR'}',
      referenceDate: json['referenceDate'] == null
          ? null
          : DateTime.tryParse('${json['referenceDate']}'),
    );
  }
}

/// Transaction d'un compte distant (montant signé en centimes).
class BankTransactionSnapshot {
  final String? providerId;
  final DateTime date;
  final DateTime? bookingDate;
  final int amountCents;
  final String currency;
  final String label;
  final String? remittance;
  final String status;

  const BankTransactionSnapshot({
    this.providerId,
    required this.date,
    this.bookingDate,
    required this.amountCents,
    required this.currency,
    required this.label,
    this.remittance,
    required this.status,
  });

  bool get isPending => status == 'pending';

  factory BankTransactionSnapshot.fromJson(Map<String, dynamic> json) {
    final rawDate = '${json['date'] ?? json['bookingDate'] ?? json['valueDate'] ?? ''}';
    final providerId = json['providerId'] ??
        json['transactionId'] ??
        json['internalTransactionId'] ??
        json['id'];
    return BankTransactionSnapshot(
      providerId: providerId == null ? null : '$providerId',
      date: DateTime.tryParse(rawDate) ?? DateTime.fromMillisecondsSinceEpoch(0),
      bookingDate: json['bookingDate'] == null
          ? null
          : DateTime.tryParse('${json['bookingDate']}'),
      amountCents: _readCents(json['amountCents'] ?? json['amount']),
      currency: '${json['currency'] ?? 'EUR'}',
      label: '${json['label'] ?? json['remittance'] ?? ''}',
      remittance: json['remittance'] as String?,
      status: '${json['status'] ?? json['bookingStatus'] ?? 'booked'}',
    );
  }
}

int _readCents(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? 0;
  return 0;
}

/// Erreur typée renvoyée par un connecteur bancaire distant.
class BankConnectorException implements Exception {
  final String code;
  final String message;
  final int? statusCode;

  const BankConnectorException(this.code, this.message, {this.statusCode});

  @override
  String toString() => 'BankConnectorException($code): $message';
}

/// Préférences non secrètes du connecteur (URL de base, dernière session).
class BankConnectorSettings {
  static const String _baseUrlKey = 'kalix.bank.connector.base_url';
  static const String _lastSessionKey = 'kalix.bank.connector.last_session';

  final SharedPreferences _prefs;

  BankConnectorSettings(this._prefs);

  static Future<BankConnectorSettings> load() async =>
      BankConnectorSettings(await SharedPreferences.getInstance());

  String? get baseUrl => _prefs.getString(_baseUrlKey);
  String? get lastSessionId => _prefs.getString(_lastSessionKey);

  Future<void> setBaseUrl(String value) =>
      _prefs.setString(_baseUrlKey, value.trim());

  Future<void> setLastSessionId(String value) =>
      _prefs.setString(_lastSessionKey, value.trim());

  Future<void> clearSession() => _prefs.remove(_lastSessionKey);

  /// Accepte HTTPS, ou HTTP uniquement pour une boucle locale de développement.
  static String? validateBaseUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return 'L’URL du connecteur est obligatoire.';
    }
    Uri uri;
    try {
      uri = Uri.parse(raw.trim());
    } catch (_) {
      return 'URL invalide.';
    }
    final host = uri.host.toLowerCase();
    final isLoopback = host == 'localhost' || host == '127.0.0.1' || host == '::1';
    if (uri.scheme == 'https') return null;
    if (uri.scheme == 'http' && isLoopback) return null;
    return 'Utilise HTTPS, sauf pour un connecteur local en http://localhost.';
  }
}

/// Client HTTP du connecteur distant. Aucun secret bancaire ne transite ici.
class RemoteBankConnector implements BankProvider {
  final http.Client client;
  final String baseUrl;
  final Duration timeout;

  RemoteBankConnector({
    required this.client,
    required this.baseUrl,
    this.timeout = const Duration(seconds: 20),
  }) {
    final error = BankConnectorSettings.validateBaseUrl(baseUrl);
    if (error != null) {
      throw BankConnectorException('INVALID_CONNECTOR_URL', error);
    }
  }

  factory RemoteBankConnector.fromSettings({
    required http.Client client,
    required BankConnectorSettings settings,
  }) {
    final url = settings.baseUrl;
    if (url == null || url.isEmpty) {
      throw const BankConnectorException(
        'CONNECTOR_NOT_CONFIGURED',
        'Configure d’abord l’URL du service bancaire distant.',
      );
    }
    return RemoteBankConnector(client: client, baseUrl: url);
  }

  @override
  String get providerId => BankProviderId.bridge;

  @override
  String get displayName => 'Bridge';

  @override
  Set<String> get supportedCountries => const {
        'FR',
      };

  @override
  Set<String> get supportedFeatures => const {
        'balances', 'transactions', 'details', 'institutions',
      };

  @override
  Future<void> checkHealth() async => await health();

  Uri _uri(String path, [Map<String, String>? query]) => Uri.parse(
        baseUrl.replaceAll(RegExp(r'/+$'), '') + path,
      ).replace(queryParameters: query);

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
  }) async {
    final url = _uri(path, query);
    late final http.Response response;
    Future<http.Response> attempt() {
      final request = http.Request(method, url)
        ..headers['Accept'] = 'application/json'
        ..headers['Content-Type'] = 'application/json';
      if (body != null) request.body = jsonEncode(body);
      return client.send(request).then(http.Response.fromStream).timeout(timeout);
    }

    try {
      try {
        response = await attempt();
      } catch (_) {
        // Une lecture se rejoue sans risque : un second essai après une
        // coupure brève. Une écriture, jamais.
        if (method != 'GET') rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 600));
        response = await attempt();
      }
    } on SocketException {
      throw const BankConnectorException(
        'CONNECTOR_UNREACHABLE',
        'Service bancaire injoignable. Vérifie l’URL et ta connexion.',
      );
    } on HttpException {
      throw const BankConnectorException(
        'CONNECTOR_INVALID_RESPONSE',
        'Réponse invalide du service bancaire.',
      );
    } catch (error) {
      if (error is BankConnectorException) rethrow;
      throw BankConnectorException(
        'CONNECTOR_TIMEOUT',
        'Le service bancaire n’a pas répondu à temps.',
      );
    }

    Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw BankConnectorException(
        'CONNECTOR_INVALID_RESPONSE',
        'Réponse JSON invalide (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final errorBody = decoded['error'];
      final error = errorBody is Map
          ? Map<String, dynamic>.from(errorBody)
          : decoded;
      final detail = '${error['detail'] ?? error['summary'] ?? error['message'] ?? ''}'
          .trim();
      throw BankConnectorException(
        'CONNECTOR_HTTP_${response.statusCode}',
        detail.isEmpty
            ? 'Erreur du service bancaire (HTTP ${response.statusCode}).'
            : detail,
        statusCode: response.statusCode,
      );
    }
    return decoded;
  }

  Future<Map<String, dynamic>> health() => _request('GET', '/health');

  @override
  Future<List<BankInstitutionInfo>> listInstitutions({String country = 'FR'}) async {
    final json = await _request('GET', '/institutions', query: {'country': country});
    final list = json['institutions'] ?? json['results'] ?? json['data'];
    if (list is! List) {
      throw const BankConnectorException(
        'CONNECTOR_INVALID_RESPONSE',
        'Liste d’établissements invalide.',
      );
    }
    return list
        .whereType<Map>()
        .map((e) => BankInstitutionInfo.fromJson(Map<String, dynamic>.from(e)))
        .where((e) => e.id.isNotEmpty)
        .toList();
  }

  @override
  Future<BankSessionInfo> createSession({
    required String institutionId,
    String? reference,
  }) async {
    final json = await _request('POST', '/sessions', body: {
      'institutionId': institutionId,
      if (reference != null && reference.isNotEmpty) 'reference': reference,
    });
    final session = BankSessionInfo.fromJson(json);
    if (session.sessionId.isEmpty || session.requisitionId.isEmpty) {
      throw const BankConnectorException(
        'CONNECTOR_INVALID_RESPONSE',
        'Session bancaire incomplète.',
      );
    }
    return session;
  }

  @override
  Future<BankSessionInfo> getSession(String sessionId) async {
    final json = await _request('GET', '/sessions/${Uri.encodeComponent(sessionId)}');
    return BankSessionInfo.fromJson({
      ...json,
      'sessionId': '${json['sessionId'] ?? sessionId}',
    });
  }

  @override
  Future<void> deleteSession(String sessionId) async {
    await _request('DELETE', '/sessions/${Uri.encodeComponent(sessionId)}');
  }

  /// Retire chez Bridge les banques qui portent ces comptes.
  Future<void> deleteSessionAccounts(
      String sessionId, List<String> accountIds) async {
    await _request('DELETE', '/sessions/${Uri.encodeComponent(sessionId)}',
        query: {'accounts': accountIds.join(',')});
  }

  @override
  Future<BankAccountSnapshot> getAccountDetails(String accountId) async {
    final json = await _request(
        'GET', '/accounts/${Uri.encodeComponent(accountId)}/details');
    final account = json['account'] ?? json;
    if (account is! Map) {
      throw const BankConnectorException(
        'CONNECTOR_INVALID_RESPONSE',
        'Détails de compte invalides.',
      );
    }
    final map = Map<String, dynamic>.from(account);
    map.putIfAbsent('id', () => accountId);
    return BankAccountSnapshot.fromJson(map);
  }

  @override
  Future<List<BankBalanceSnapshot>> getAccountBalances(String accountId) async {
    final json = await _request(
        'GET', '/accounts/${Uri.encodeComponent(accountId)}/balances');
    final list = json['balances'];
    if (list is! List) {
      throw const BankConnectorException(
        'CONNECTOR_INVALID_RESPONSE',
        'Soldes invalides.',
      );
    }
    return list
        .whereType<Map>()
        .map((e) => BankBalanceSnapshot.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  Future<List<BankTransactionSnapshot>> getAccountTransactions({
    required String accountId,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    final query = <String, String>{
      if (dateFrom != null) 'date_from': dateFrom.toIso8601String().substring(0, 10),
      if (dateTo != null) 'date_to': dateTo.toIso8601String().substring(0, 10),
    };
    final json = await _request(
      'GET',
      '/accounts/${Uri.encodeComponent(accountId)}/transactions',
      query: query.isEmpty ? null : query,
    );
    final list = json['transactions'];
    if (list is! List) {
      throw const BankConnectorException(
        'CONNECTOR_INVALID_RESPONSE',
        'Opérations invalides.',
      );
    }
    return list
        .whereType<Map>()
        .map((e) => BankTransactionSnapshot.fromJson(Map<String, dynamic>.from(e)))
        .where((e) => e.date.millisecondsSinceEpoch > 0)
        .toList();
  }
}
