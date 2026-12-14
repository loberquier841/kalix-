import 'dart:convert';

import 'package:http/http.dart' as http;

/// A typed API/transport/protocol error from the Bridge connector.
///
/// Only response-body error fields are surfaced. Credentials and tokens are
/// scrubbed before they can reach [summary] or [detail].
class BridgeApiException implements Exception {
  const BridgeApiException({
    required this.statusCode,
    required this.summary,
    this.detail = '',
    this.code,
  });

  /// HTTP status returned by Bridge, or `0` for local/transport errors.
  final int statusCode;
  final String summary;
  final String detail;

  /// Bridge error code (e.g. `invalid_client_credentials`), when present.
  final String? code;

  @override
  String toString() {
    final buffer = StringBuffer()
      ..write('BridgeApiException(statusCode: $statusCode')
      ..write(', summary: $summary')
      ..write(', detail: $detail');
    if (code != null && code!.isNotEmpty) {
      buffer.write(', code: $code');
    }
    return '$buffer)';
  }
}

/// A Bridge end-user: its uuid plus a cached access token.
class BridgeUser {
  const BridgeUser({
    required this.uuid,
    required this.externalUserId,
    required this.accessToken,
    required this.expiresAt,
  });

  final String uuid;
  final String externalUserId;
  final String accessToken;
  final DateTime expiresAt;

  bool get isExpired => DateTime.now().toUtc().isAfter(expiresAt);
}

/// Minimal, non-Flutter Bridge API (bridgeapi.io, by Bankin'/Perspecteev)
/// client.
///
/// Implements the subset of the documented REST API
/// (https://docs.bridgeapi.io, fetched 2026-12-14) needed to run the
/// Bridge Connect webview flow and read accounts/transactions once a
/// connection (an "item") exists: `POST /v3/aggregation/users`,
/// `POST /v3/aggregation/authorization/token`,
/// `POST /v3/aggregation/connect-sessions`, `GET /v3/aggregation/accounts`,
/// `GET /v3/aggregation/transactions`. Every request carries `Client-Id`,
/// `Client-Secret` and `Bridge-Version` headers (never logged). Tokens and
/// credentials are held only in this object's memory: there is no
/// persistence, no logging, no secret echo in exceptions.
class BridgeClient {
  BridgeClient({
    required this.clientId,
    required this.clientSecret,
    http.Client? client,
  }) : _client = client ?? http.Client() {
    if (clientId.isEmpty || clientSecret.isEmpty) {
      throw const BridgeApiException(
        statusCode: 0,
        summary: 'Invalid configuration',
        detail: 'Bridge Client-Id and Client-Secret must not be empty.',
      );
    }
    _sensitiveValues
      ..add(clientId)
      ..add(clientSecret);
  }

  /// Bridge app credentials. Sandbox and production are separate Bridge
  /// *applications*, each with its own pair — not separate domains: every
  /// request goes to `https://api.bridgeapi.io`.
  final String clientId;
  final String clientSecret;

  /// Pinned per DEC-037 (fetched from docs.bridgeapi.io on 2026-12-14). The
  /// API rejects requests with no `Bridge-Version` header or an unknown one.
  static const String apiVersion = '2025-01-15';

  final http.Client _client;

  final Set<String> _sensitiveValues = <String>{};

  static final Uri _base = Uri.https('api.bridgeapi.io', '');

  /// `POST /v3/aggregation/users` — creates a Bridge user bound to
  /// [externalUserId] (letters, digits, `-`, `_`; 1-128 chars). Calling this
  /// again with the same id is expected to be used for "does this user
  /// already exist" flows by callers; Bridge's own idempotency for a
  /// duplicate external id is not documented here, so callers should keep
  /// their own id ↔ uuid mapping rather than relying on it.
  Future<String> createUser({required String externalUserId}) async {
    final response = await _send(
      'POST',
      '/v3/aggregation/users',
      body: <String, dynamic>{'external_user_id': externalUserId},
      authToken: null,
    );
    final json = _objectFromResponse(response, 'v3/aggregation/users');
    return _requireString(json, 'uuid', 'v3/aggregation/users', response.statusCode);
  }

  /// `POST /v3/aggregation/authorization/token` — exchanges a user
  /// identifier for a bearer token valid 2 hours (UTC).
  Future<BridgeUser> createUserToken({required String externalUserId}) async {
    final response = await _send(
      'POST',
      '/v3/aggregation/authorization/token',
      body: <String, dynamic>{'external_user_id': externalUserId},
      authToken: null,
    );
    final json = _objectFromResponse(response, 'v3/aggregation/authorization/token');
    final accessToken = _requireString(
      json,
      'access_token',
      'v3/aggregation/authorization/token',
      response.statusCode,
    );
    _sensitiveValues.add(accessToken);
    final expiresAtText = _requireString(
      json,
      'expires_at',
      'v3/aggregation/authorization/token',
      response.statusCode,
    );
    final expiresAt = DateTime.tryParse(expiresAtText);
    if (expiresAt == null) {
      throw BridgeApiException(
        statusCode: response.statusCode,
        summary: 'Invalid response',
        detail: 'authorization/token response has an unparseable "expires_at".',
      );
    }
    final userObject = json['user'];
    final uuid = userObject is Map ? _text(userObject['uuid']) : null;
    return BridgeUser(
      uuid: uuid ?? '',
      externalUserId: externalUserId,
      accessToken: accessToken,
      expiresAt: expiresAt,
    );
  }

  /// `POST /v3/aggregation/connect-sessions` — creates a Bridge Connect
  /// webview session for [user] and returns its `url` to open in a browser.
  ///
  /// [accountTypes] is `'all'` or `'payment'` (Bridge default). [callbackUrl]
  /// must be on the Bridge app's authorized redirect domains.
  Future<Uri> createConnectSessionUrl({
    required BridgeUser user,
    required String userEmail,
    String? callbackUrl,
    String accountTypes = 'all',
    String? countryCode,
  }) async {
    final body = <String, dynamic>{
      'user_email': userEmail,
      'account_types': accountTypes,
    };
    if (callbackUrl != null && callbackUrl.isNotEmpty) {
      body['callback_url'] = callbackUrl;
    }
    if (countryCode != null && countryCode.isNotEmpty) {
      body['country_code'] = countryCode;
    }
    final response = await _send(
      'POST',
      '/v3/aggregation/connect-sessions',
      body: body,
      authToken: user.accessToken,
    );
    final json = _objectFromResponse(response, 'v3/aggregation/connect-sessions');
    final url = _requireString(
      json,
      'url',
      'v3/aggregation/connect-sessions',
      response.statusCode,
    );
    final parsed = Uri.tryParse(url);
    if (parsed == null) {
      throw BridgeApiException(
        statusCode: response.statusCode,
        summary: 'Invalid response',
        detail: 'connect-sessions response has an unparseable "url".',
      );
    }
    return parsed;
  }

  /// `GET /v3/aggregation/accounts` — the user's linked accounts, across all
  /// their items unless [itemId] narrows it to one. Follows
  /// `pagination.next_uri` until exhausted.
  Future<List<Map<String, dynamic>>> listAccounts({
    required BridgeUser user,
    int? itemId,
  }) {
    final query = <String, String>{if (itemId != null) 'item_id': '$itemId'};
    return _paginated(
      path: '/v3/aggregation/accounts',
      query: query,
      authToken: user.accessToken,
      context: 'v3/aggregation/accounts',
    );
  }

  /// `GET /v3/aggregation/transactions` — transactions for the user,
  /// optionally narrowed to one account. Follows `pagination.next_uri`
  /// until exhausted.
  Future<List<Map<String, dynamic>>> listTransactions({
    required BridgeUser user,
    String? accountId,
    String? minDate,
    String? maxDate,
  }) {
    final query = <String, String>{
      if (accountId != null && accountId.isNotEmpty) 'account_id': accountId,
      if (minDate != null && minDate.isNotEmpty) 'min_date': minDate,
      if (maxDate != null && maxDate.isNotEmpty) 'max_date': maxDate,
    };
    return _paginated(
      path: '/v3/aggregation/transactions',
      query: query,
      authToken: user.accessToken,
      context: 'v3/aggregation/transactions',
    );
  }

  Future<List<Map<String, dynamic>>> _paginated({
    required String path,
    required Map<String, String> query,
    required String authToken,
    required String context,
  }) async {
    final result = <Map<String, dynamic>>[];
    Uri uri = _base.replace(path: path, queryParameters: query.isEmpty ? null : query);
    var guard = 0;
    while (true) {
      guard++;
      if (guard > 200) {
        // Defends against a malformed/looping next_uri; 200 pages at the
        // documented max limit (500) is already 100k resources.
        break;
      }
      final response = await _sendUri('GET', uri, authToken: authToken);
      final json = _objectFromResponse(response, context);
      result.addAll(_asList(json['resources'], '$context.resources', response.statusCode));
      final pagination = json['pagination'];
      final nextUri = pagination is Map ? _text(pagination['next_uri']) : null;
      if (nextUri == null) {
        break;
      }
      final next = Uri.tryParse(nextUri);
      if (next == null) {
        break;
      }
      uri = next.hasScheme ? next : _base.replace(path: next.path, query: next.query);
    }
    return result;
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    required String? authToken,
  }) {
    final uri = _base.replace(path: path, queryParameters: query == null || query.isEmpty ? null : query);
    return _sendUri(method, uri, body: body, authToken: authToken);
  }

  Future<http.Response> _sendUri(
    String method,
    Uri uri, {
    Map<String, dynamic>? body,
    required String? authToken,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Client-Id': clientId,
      'Client-Secret': clientSecret,
      'Bridge-Version': apiVersion,
    };
    if (body != null) {
      headers['Content-Type'] = 'application/json';
    }
    if (authToken != null && authToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $authToken';
    }

    final request = http.Request(method, uri)..headers.addAll(headers);
    if (body != null) {
      request.body = jsonEncode(body);
    }

    try {
      final streamed = await _client.send(request);
      return await http.Response.fromStream(streamed);
    } catch (_) {
      throw const BridgeApiException(
        statusCode: 0,
        summary: 'Transport error',
        detail: 'Unable to complete the Bridge request.',
      );
    }
  }

  Object? _decode(http.Response response) {
    if (response.body.trim().isEmpty) {
      throw BridgeApiException(
        statusCode: response.statusCode,
        summary: 'Invalid response',
        detail: 'Bridge returned an empty response body.',
      );
    }
    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw BridgeApiException(
        statusCode: response.statusCode,
        summary: 'Invalid response',
        detail: 'Bridge returned a non-JSON response body.',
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
    String? code;
    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      decoded = null;
    }
    if (decoded is Map) {
      final errors = decoded['errors'];
      if (errors is List && errors.isNotEmpty && errors.first is Map) {
        final first = errors.first as Map;
        code = _text(first['code']);
        summary = _text(first['message']) ?? code ?? summary;
        detail = _text(first['property']) ?? '';
      }
    }
    throw BridgeApiException(
      statusCode: status,
      summary: _scrub(summary),
      detail: _scrub(detail),
      code: code == null ? null : _scrub(code),
    );
  }

  Map<String, dynamic> _objectFromResponse(http.Response response, String context) {
    _throwIfError(response);
    final decoded = _decode(response);
    if (decoded is! Map) {
      throw BridgeApiException(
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

  List<Map<String, dynamic>> _asList(Object? value, String context, int statusCode) {
    if (value is! List) {
      throw BridgeApiException(
        statusCode: statusCode,
        summary: 'Invalid response',
        detail: '$context was not a JSON list.',
      );
    }
    return value.map((dynamic item) {
      if (item is! Map) {
        throw BridgeApiException(
          statusCode: statusCode,
          summary: 'Invalid response',
          detail: '$context contains a non-object item.',
        );
      }
      return item.map((key, v) => MapEntry(key.toString(), v));
    }).toList();
  }

  String _requireString(
    Map<String, dynamic> json,
    String key,
    String context,
    int statusCode,
  ) {
    final value = _text(json[key]);
    if (value == null) {
      throw BridgeApiException(
        statusCode: statusCode,
        summary: 'Invalid response',
        detail: '$context response is missing a non-empty "$key" field.',
      );
    }
    return value;
  }

  String? _text(Object? value) {
    if (value is String) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    return null;
  }

  String _scrub(String value) {
    if (value.isEmpty) {
      return value;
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
