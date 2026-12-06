import 'dart:convert';

import 'package:http/http.dart' as http;

/// Official GoCardless Bank Account Data base URL.
const String defaultGoCardlessBaseUrl =
    'https://bankaccountdata.gocardless.com';

/// A typed API/transport/protocol error from the GoCardless connector.
///
/// Only response-body error fields are surfaced. Credentials and tokens are
/// scrubbed before they can reach [summary] or [detail], and this exception
/// never carries the request body.
class GoCardlessApiException implements Exception {
  const GoCardlessApiException({
    required this.statusCode,
    required this.summary,
    this.detail = '',
    this.type,
  });

  /// HTTP status returned by GoCardless, or `0` for local/transport errors.
  final int statusCode;
  final String summary;
  final String detail;
  final String? type;

  @override
  String toString() {
    final buffer = StringBuffer()
      ..write('GoCardlessApiException(statusCode: $statusCode')
      ..write(', summary: $summary')
      ..write(', detail: $detail');
    if (type != null && type!.isNotEmpty) {
      buffer.write(', type: $type');
    }
    return '$buffer)';
  }
}

/// Result of `POST /api/v2/token/new/`.
class TokenPair {
  const TokenPair({
    required this.accessToken,
    required this.accessExpires,
    required this.refreshToken,
    required this.refreshExpires,
    DateTime? accessExpiresAt,
    DateTime? refreshExpiresAt,
  })  : _accessExpiresAt = accessExpiresAt,
        _refreshExpiresAt = refreshExpiresAt;

  final String accessToken;
  final String refreshToken;

  /// Lifetimes in seconds, exactly as returned by GoCardless.
  final int accessExpires;
  final int refreshExpires;

  final DateTime? _accessExpiresAt;
  final DateTime? _refreshExpiresAt;

  DateTime get accessExpiresAt =>
      _accessExpiresAt ?? DateTime.now().add(Duration(seconds: accessExpires));
  DateTime get refreshExpiresAt =>
      _refreshExpiresAt ?? DateTime.now().add(Duration(seconds: refreshExpires));
}

/// Result of `POST /api/v2/token/refresh/` (no refresh token is returned).
class AccessToken {
  const AccessToken({
    required this.accessToken,
    required this.accessExpires,
    required this.expiresAt,
  });

  final String accessToken;
  final int accessExpires;
  final DateTime expiresAt;
}

/// Minimal, non-Flutter GoCardless Bank Account Data client.
///
/// Tokens and credentials are held only in this object's memory. There is no
/// persistence, no logging and no secret echo in exceptions.
class GoCardlessClient {
  GoCardlessClient({
    http.Client? client,
    this.baseUrl = defaultGoCardlessBaseUrl,
  })  : _client = client ?? http.Client(),
        _baseUri = Uri.parse(baseUrl);

  static const String _tokenNewPath = '/api/v2/token/new/';
  static const String _tokenRefreshPath = '/api/v2/token/refresh/';
  static const String _institutionsPath = '/api/v2/institutions/';
  static const String _agreementsPath = '/api/v2/agreements/enduser/';
  static const String _requisitionsPath = '/api/v2/requisitions/';

  final http.Client _client;
  final String baseUrl;
  final Uri _baseUri;

  final Set<String> _sensitiveValues = <String>{};

  String? _secretId;
  String? _secretKey;
  String? _accessToken;
  String? _refreshToken;
  DateTime? _accessExpiresAt;
  DateTime? _refreshExpiresAt;

  /// Whether an access token is currently held in memory.
  bool get hasAccessToken => _accessToken != null && _accessToken!.isNotEmpty;

  /// Local expiry estimate for the in-memory access token.
  DateTime? get accessTokenExpiresAt => _accessExpiresAt;

  /// Exchanges application credentials for an access/refresh token pair.
  Future<TokenPair> obtainTokenPair({
    required String secretId,
    required String secretKey,
  }) async {
    if (secretId.isEmpty || secretKey.isEmpty) {
      throw const GoCardlessApiException(
        statusCode: 0,
        summary: 'Invalid configuration',
        detail: 'GoCardless secret_id and secret_key must not be empty.',
      );
    }

    _secretId = secretId;
    _secretKey = secretKey;
    _sensitiveValues
      ..add(secretId)
      ..add(secretKey);

    final response = await _send(
      'POST',
      _tokenNewPath,
      body: <String, dynamic>{
        'secret_id': secretId,
        'secret_key': secretKey,
      },
      authenticated: false,
    );
    final json = _objectFromResponse(response, 'token/new');
    final access = _requireString(json, 'access', 'token/new', response.statusCode);
    final refresh =
        _requireString(json, 'refresh', 'token/new', response.statusCode);
    final accessExpires =
        _requireInt(json, 'access_expires', 'token/new', response.statusCode);
    final refreshExpires =
        _requireInt(json, 'refresh_expires', 'token/new', response.statusCode);

    _sensitiveValues
      ..add(access)
      ..add(refresh);
    _accessToken = access;
    _refreshToken = refresh;
    _accessExpiresAt = DateTime.now().add(Duration(seconds: accessExpires));
    _refreshExpiresAt = DateTime.now().add(Duration(seconds: refreshExpires));

    return TokenPair(
      accessToken: access,
      accessExpires: accessExpires,
      refreshToken: refresh,
      refreshExpires: refreshExpires,
      accessExpiresAt: _accessExpiresAt,
      refreshExpiresAt: _refreshExpiresAt,
    );
  }

  /// Exchanges the in-memory (or supplied) refresh token for a new access token.
  Future<AccessToken> refreshAccessToken({String? refresh}) async {
    final refreshToken = refresh ?? _refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      throw const GoCardlessApiException(
        statusCode: 0,
        summary: 'Missing refresh token',
        detail: 'Call obtainTokenPair first or supply a refresh token.',
      );
    }
    _sensitiveValues.add(refreshToken);

    final response = await _send(
      'POST',
      _tokenRefreshPath,
      body: <String, dynamic>{'refresh': refreshToken},
      authenticated: false,
    );
    final json = _objectFromResponse(response, 'token/refresh');
    final access =
        _requireString(json, 'access', 'token/refresh', response.statusCode);
    final expires =
        _requireInt(json, 'access_expires', 'token/refresh', response.statusCode);

    _sensitiveValues.add(access);
    _accessToken = access;
    _accessExpiresAt = DateTime.now().add(Duration(seconds: expires));

    return AccessToken(
      accessToken: access,
      accessExpires: expires,
      expiresAt: _accessExpiresAt!,
    );
  }

  /// Ensures a usable access token exists, refreshing or re-authenticating if
  /// necessary. Refresh tokens are never written to disk.
  Future<void> ensureValidToken() async {
    if (hasAccessToken && !_isExpiring(_accessExpiresAt)) {
      return;
    }

    final refresh = _refreshToken;
    if (refresh != null &&
        refresh.isNotEmpty &&
        !_isExpiring(_refreshExpiresAt)) {
      try {
        await refreshAccessToken(refresh: refresh);
        return;
      } on GoCardlessApiException {
        // Fall through: a fresh credential exchange is the only remaining option.
      }
    }

    final secretId = _secretId;
    final secretKey = _secretKey;
    if (secretId == null || secretKey == null) {
      throw const GoCardlessApiException(
        statusCode: 0,
        summary: 'Missing access token',
        detail: 'Call obtainTokenPair before using authenticated endpoints.',
      );
    }
    await obtainTokenPair(secretId: secretId, secretKey: secretKey);
  }

  Future<List<Map<String, dynamic>>> listInstitutions({String? country}) async {
    final response = await _send(
      'GET',
      _institutionsPath,
      query: country == null || country.isEmpty
          ? null
          : <String, String>{'country': country},
    );
    final decoded = _listFromResponse(response, 'institutions');
    return decoded
        .map((dynamic item) => _asMap(item, 'institutions', response.statusCode))
        .toList();
  }

  Future<Map<String, dynamic>> createEndUserAgreement({
    required String institutionId,
    int maxHistoricalDays = 730,
    int accessValidForDays = 90,
    List<String> accessScope = const <String>[
      'balances',
      'details',
      'transactions',
    ],
  }) async {
    final response = await _send(
      'POST',
      _agreementsPath,
      body: <String, dynamic>{
        'institution_id': institutionId,
        'max_historical_days': maxHistoricalDays,
        'access_valid_for_days': accessValidForDays,
        'access_scope': accessScope,
      },
    );
    final json = _objectFromResponse(response, 'agreements/enduser');
    _requireString(json, 'id', 'agreements/enduser', response.statusCode);
    return json;
  }

  Future<Map<String, dynamic>> createRequisition({
    required String redirect,
    required String institutionId,
    required String reference,
    required String agreement,
    String userLanguage = 'FR',
  }) async {
    final response = await _send(
      'POST',
      _requisitionsPath,
      body: <String, dynamic>{
        'redirect': redirect,
        'institution_id': institutionId,
        'reference': reference,
        'agreement': agreement,
        'user_language': userLanguage,
      },
    );
    final json = _objectFromResponse(response, 'requisitions');
    _requireString(json, 'id', 'requisitions', response.statusCode);
    _requireString(json, 'link', 'requisitions', response.statusCode);
    _requireString(json, 'status', 'requisitions', response.statusCode);
    return json;
  }

  Future<Map<String, dynamic>> getRequisition(String requisitionId) async {
    final response =
        await _send('GET', '$_requisitionsPath${_segment(requisitionId)}/');
    final json = _objectFromResponse(response, 'requisitions/{id}');
    _requireString(json, 'id', 'requisitions/{id}', response.statusCode);
    _requireString(json, 'status', 'requisitions/{id}', response.statusCode);
    return json;
  }

  Future<void> deleteRequisition(String requisitionId) async {
    final response =
        await _send('DELETE', '$_requisitionsPath${_segment(requisitionId)}/');
    _throwIfError(response);
  }

  Future<Map<String, dynamic>> getAccountDetails(String accountId) async {
    final response =
        await _send('GET', '/api/v2/accounts/${_segment(accountId)}/details/');
    final json = _objectFromResponse(response, 'accounts/{id}/details');
    _asMap(json['account'], 'accounts/{id}/details.account', response.statusCode);
    return json;
  }

  Future<Map<String, dynamic>> getAccountBalances(String accountId) async {
    final response =
        await _send('GET', '/api/v2/accounts/${_segment(accountId)}/balances/');
    final json = _objectFromResponse(response, 'accounts/{id}/balances');
    if (json['balances'] is! List) {
      throw GoCardlessApiException(
        statusCode: response.statusCode,
        summary: 'Invalid response',
        detail: 'accounts/{id}/balances response is missing a balances list.',
      );
    }
    return json;
  }

  Future<Map<String, dynamic>> getAccountTransactions(
    String accountId, {
    String? dateFrom,
    String? dateTo,
  }) async {
    final query = <String, String>{};
    if (dateFrom != null && dateFrom.isNotEmpty) {
      query['date_from'] = dateFrom;
    }
    if (dateTo != null && dateTo.isNotEmpty) {
      query['date_to'] = dateTo;
    }
    final response = await _send(
      'GET',
      '/api/v2/accounts/${_segment(accountId)}/transactions/',
      query: query.isEmpty ? null : query,
    );
    final json = _objectFromResponse(response, 'accounts/{id}/transactions');
    _asMap(
      json['transactions'],
      'accounts/{id}/transactions.transactions',
      response.statusCode,
    );
    return json;
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    bool authenticated = true,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) {
      headers['Content-Type'] = 'application/json';
    }
    if (authenticated) {
      final token = _accessToken;
      if (token == null || token.isEmpty) {
        throw const GoCardlessApiException(
          statusCode: 0,
          summary: 'Missing access token',
          detail: 'Call obtainTokenPair before using authenticated endpoints.',
        );
      }
      headers['Authorization'] = 'Bearer $token';
    }

    final request = http.Request(method, _uri(path, query))
      ..headers.addAll(headers);
    if (body != null) {
      request.body = jsonEncode(body);
    }

    try {
      final streamed = await _client.send(request);
      return await http.Response.fromStream(streamed);
    } catch (_) {
      throw const GoCardlessApiException(
        statusCode: 0,
        summary: 'Transport error',
        detail: 'Unable to complete the GoCardless request.',
      );
    }
  }

  Uri _uri(String path, Map<String, String>? query) {
    final base = _baseUri.toString();
    final trimmed = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    final uri = Uri.parse('$trimmed$path');
    if (query == null || query.isEmpty) {
      return uri;
    }
    return uri.replace(
      queryParameters: <String, String>{...uri.queryParameters, ...query},
    );
  }

  String _segment(String value) => Uri.encodeComponent(value);

  bool _isExpiring(DateTime? time) {
    if (time == null) {
      return true;
    }
    return DateTime.now().add(const Duration(seconds: 60)).isAfter(time);
  }

  Object? _decode(http.Response response) {
    if (response.body.trim().isEmpty) {
      throw GoCardlessApiException(
        statusCode: response.statusCode,
        summary: 'Invalid response',
        detail: 'GoCardless returned an empty response body.',
      );
    }
    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw GoCardlessApiException(
        statusCode: response.statusCode,
        summary: 'Invalid response',
        detail: 'GoCardless returned a non-JSON response body.',
      );
    }
  }

  void _throwIfError(http.Response response) {
    if (response.statusCode < 400) {
      return;
    }
    final status = response.statusCode;
    var summary = _defaultSummary(status);
    var detail = '';
    String? type;
    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      decoded = null;
    }
    if (decoded is Map) {
      summary = _text(decoded['summary']) ?? _text(decoded['detail']) ?? summary;
      detail = _text(decoded['detail']) ?? '';
      type = _text(decoded['type']);
    }
    throw GoCardlessApiException(
      statusCode: status,
      summary: _scrub(summary),
      detail: _scrub(detail),
      type: type == null ? null : _scrub(type),
    );
  }

  Map<String, dynamic> _objectFromResponse(
    http.Response response,
    String context,
  ) {
    _throwIfError(response);
    final decoded = _decode(response);
    if (decoded is! Map) {
      throw GoCardlessApiException(
        statusCode: response.statusCode,
        summary: 'Invalid response',
        detail: '$context response was not a JSON object.',
      );
    }
    final result = <String, dynamic>{};
    for (final entry in decoded.entries) {
      result[entry.key.toString()] = entry.value;
    }
    return result;
  }

  List<dynamic> _listFromResponse(http.Response response, String context) {
    _throwIfError(response);
    final decoded = _decode(response);
    if (decoded is! List) {
      throw GoCardlessApiException(
        statusCode: response.statusCode,
        summary: 'Invalid response',
        detail: '$context response was not a JSON list.',
      );
    }
    return decoded;
  }

  Map<String, dynamic> _asMap(Object? value, String context, int statusCode) {
    if (value is! Map) {
      throw GoCardlessApiException(
        statusCode: statusCode,
        summary: 'Invalid response',
        detail: '$context was not a JSON object.',
      );
    }
    final result = <String, dynamic>{};
    for (final entry in value.entries) {
      result[entry.key.toString()] = entry.value;
    }
    return result;
  }

  String _requireString(
    Map<String, dynamic> json,
    String key,
    String context,
    int statusCode,
  ) {
    final value = _text(json[key]);
    if (value == null || value.isEmpty) {
      throw GoCardlessApiException(
        statusCode: statusCode,
        summary: 'Invalid response',
        detail: '$context response is missing a non-empty "$key" field.',
      );
    }
    return value;
  }

  int _requireInt(
    Map<String, dynamic> json,
    String key,
    String context,
    int statusCode,
  ) {
    final value = json[key];
    final parsed = value is int
        ? value
        : value is String
            ? int.tryParse(value)
            : null;
    if (parsed == null) {
      throw GoCardlessApiException(
        statusCode: statusCode,
        summary: 'Invalid response',
        detail: '$context response is missing a valid integer "$key" field.',
      );
    }
    return parsed;
  }

  String? _text(Object? value) {
    if (value is String) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    return null;
  }

  String _scrub(String? value) {
    if (value == null || value.isEmpty) {
      return '';
    }
    var result = value;
    for (final secret in _sensitiveValues) {
      if (secret.isNotEmpty) {
        result = result.replaceAll(secret, '[REDACTED]');
      }
    }
    return result;
  }

  String _defaultSummary(int status) {
    switch (status) {
      case 400:
        return 'Bad request';
      case 401:
        return 'Unauthorized';
      case 403:
        return 'Forbidden';
      case 404:
        return 'Not found';
      case 409:
        return 'Conflict';
      case 429:
        return 'Too many requests';
      case 500:
        return 'Internal server error';
      case 502:
        return 'Bad gateway';
      case 503:
        return 'Service unavailable';
      default:
        return 'HTTP $status';
    }
  }
}
