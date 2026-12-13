import 'dart:convert';

import 'package:http/http.dart' as http;

/// A typed API/transport/protocol error from the Powens connector.
///
/// Only response-body error fields are surfaced. Credentials and tokens are
/// scrubbed before they can reach [summary] or [detail].
class PowensApiException implements Exception {
  const PowensApiException({
    required this.statusCode,
    required this.summary,
    this.detail = '',
    this.code,
  });

  /// HTTP status returned by Powens, or `0` for local/transport errors.
  final int statusCode;
  final String summary;
  final String detail;

  /// Powens error code (e.g. `wrongpass`), when the response carried one.
  final String? code;

  @override
  String toString() {
    final buffer = StringBuffer()
      ..write('PowensApiException(statusCode: $statusCode')
      ..write(', summary: $summary')
      ..write(', detail: $detail');
    if (code != null && code!.isNotEmpty) {
      buffer.write(', code: $code');
    }
    return '$buffer)';
  }
}

/// Minimal, non-Flutter Powens (Open Finance) API client.
///
/// Implements the subset of the documented REST API
/// (https://docs.powens.com/api-reference) needed to run the connect
/// webview flow and read accounts/transactions once a connection exists:
/// `/auth/init`, `/auth/token/code`, `/auth/token/access`, `/auth/token`
/// (service), `/users/{id}/connections`, `/users/{id}/accounts`,
/// `/users/{id}/transactions`. Tokens and credentials are held only in this
/// object's memory: there is no persistence, no logging, no secret echo in
/// exceptions.
class PowensClient {
  PowensClient({
    required this.domain,
    http.Client? client,
  }) : _client = client ?? http.Client();

  /// Powens domain, e.g. `kalix-sandbox.biapi.pro` (without scheme).
  final String domain;

  final http.Client _client;

  final Set<String> _sensitiveValues = <String>{};

  Uri get _base => Uri.https(domain, '/2.0');

  /// `POST /auth/init` — creates a permanent user and returns its token.
  ///
  /// A permanent user requires [clientId]/[clientSecret]; this connector
  /// always creates permanent users so a connection can be polled without
  /// depending on capturing the webview's redirect callback.
  Future<PowensUser> createUser({
    required String clientId,
    required String clientSecret,
  }) async {
    if (clientId.isEmpty || clientSecret.isEmpty) {
      throw const PowensApiException(
        statusCode: 0,
        summary: 'Invalid configuration',
        detail: 'Powens client_id and client_secret must not be empty.',
      );
    }
    _sensitiveValues
      ..add(clientId)
      ..add(clientSecret);

    final response = await _send(
      'POST',
      '/auth/init',
      body: <String, dynamic>{
        'client_id': clientId,
        'client_secret': clientSecret,
      },
      authToken: null,
    );
    final json = _objectFromResponse(response, 'auth/init');
    final authToken = _requireString(json, 'auth_token', 'auth/init', response.statusCode);
    final idUser = json['id_user'];
    if (idUser is! int) {
      throw PowensApiException(
        statusCode: response.statusCode,
        summary: 'Invalid response',
        detail: 'auth/init response is missing an integer "id_user" field.',
      );
    }
    _sensitiveValues.add(authToken);
    return PowensUser(idUser: idUser, authToken: authToken);
  }

  /// `GET /auth/token/code` — a short-lived (30 min) code usable once in the
  /// connect webview URL, for a user that already has a permanent token.
  Future<String> createTemporaryCode(String userAuthToken) async {
    final response = await _send('GET', '/auth/token/code', authToken: userAuthToken);
    final json = _objectFromResponse(response, 'auth/token/code');
    return _requireString(json, 'code', 'auth/token/code', response.statusCode);
  }

  /// Builds the connect webview URL the holder's browser must open.
  ///
  /// [institutionId] is Powens' `connector_uuid` (or numeric `id_connector`
  /// as a string); passing it skips the bank picker. [redirectUri] must be
  /// on the console's whitelist for [clientId].
  Uri buildConnectWebviewUrl({
    required String clientId,
    required String redirectUri,
    required String temporaryCode,
    required String institutionId,
    String lang = 'fr',
    String? state,
  }) {
    final query = <String, String>{
      'domain': domain,
      'client_id': clientId,
      'redirect_uri': redirectUri,
      'code': temporaryCode,
    };
    if (institutionId.isNotEmpty) {
      // Powens accepts either a connector UUID or a numeric id; both are
      // passed through the same `connector_uuid` query parameter form here,
      // since KALIX always stores institution ids as opaque strings.
      query['connector_uuid'] = institutionId;
    }
    if (state != null && state.isNotEmpty) {
      query['state'] = state;
    }
    return Uri.https('webview.powens.com', '/$lang/connect', query);
  }

  /// `GET /users/{idUser}/connections` — lists a user's bank connections.
  Future<List<Map<String, dynamic>>> listConnections({
    required int idUser,
    required String authToken,
  }) async {
    final response = await _send(
      'GET',
      '/users/$idUser/connections',
      authToken: authToken,
    );
    final json = _objectFromResponse(response, 'users/{id}/connections');
    return _asList(json['connections'], 'users/{id}/connections.connections', response.statusCode);
  }

  /// `DELETE /users/{idUser}/connections/{connectionId}` — disconnects
  /// (hard delete: accounts, transactions and balances are erased).
  Future<void> deleteConnection({
    required int idUser,
    required int connectionId,
    required String authToken,
  }) async {
    final response = await _send(
      'DELETE',
      '/users/$idUser/connections/$connectionId',
      authToken: authToken,
    );
    _throwIfError(response);
  }

  /// `GET /users/{idUser}/accounts` — the user's enabled accounts.
  Future<List<Map<String, dynamic>>> listAccounts({
    required int idUser,
    required String authToken,
  }) async {
    final response = await _send(
      'GET',
      '/users/$idUser/accounts',
      authToken: authToken,
    );
    final json = _objectFromResponse(response, 'users/{id}/accounts');
    return _asList(json['accounts'], 'users/{id}/accounts.accounts', response.statusCode);
  }

  /// `GET /users/{idUser}/accounts/{accountId}` — a single account.
  Future<Map<String, dynamic>> getAccount({
    required int idUser,
    required String accountId,
    required String authToken,
  }) async {
    final response = await _send(
      'GET',
      '/users/$idUser/accounts/${_segment(accountId)}',
      authToken: authToken,
    );
    return _objectFromResponse(response, 'users/{id}/accounts/{id}');
  }

  /// `GET /users/{idUser}/accounts/{accountId}/transactions` — booked and
  /// coming (pending) transactions for one account. `limit` is required by
  /// Powens (max 1000); dates use `application_date` by default.
  Future<List<Map<String, dynamic>>> getAccountTransactions({
    required int idUser,
    required String accountId,
    required String authToken,
    int limit = 1000,
    String? minDate,
    String? maxDate,
  }) async {
    final query = <String, String>{'limit': '$limit', 'all': ''};
    if (minDate != null && minDate.isNotEmpty) {
      query['min_date'] = minDate;
    }
    if (maxDate != null && maxDate.isNotEmpty) {
      query['max_date'] = maxDate;
    }
    final response = await _send(
      'GET',
      '/users/$idUser/accounts/${_segment(accountId)}/transactions',
      query: query,
      authToken: authToken,
    );
    final json = _objectFromResponse(response, 'users/{id}/accounts/{id}/transactions');
    return _asList(
      json['transactions'],
      'users/{id}/accounts/{id}/transactions.transactions',
      response.statusCode,
    );
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    required String? authToken,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) {
      headers['Content-Type'] = 'application/x-www-form-urlencoded';
    }
    if (authToken != null && authToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $authToken';
    }

    var uri = _base.replace(path: '${_base.path}$path');
    if (query != null && query.isNotEmpty) {
      uri = uri.replace(queryParameters: <String, String>{...uri.queryParameters, ...query});
    }

    final request = http.Request(method, uri)..headers.addAll(headers);
    if (body != null) {
      request.bodyFields = body.map((key, value) => MapEntry(key, '$value'));
    }

    try {
      final streamed = await _client.send(request);
      return await http.Response.fromStream(streamed);
    } catch (_) {
      throw const PowensApiException(
        statusCode: 0,
        summary: 'Transport error',
        detail: 'Unable to complete the Powens request.',
      );
    }
  }

  String _segment(String value) => Uri.encodeComponent(value);

  Object? _decode(http.Response response) {
    if (response.body.trim().isEmpty) {
      throw PowensApiException(
        statusCode: response.statusCode,
        summary: 'Invalid response',
        detail: 'Powens returned an empty response body.',
      );
    }
    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw PowensApiException(
        statusCode: response.statusCode,
        summary: 'Invalid response',
        detail: 'Powens returned a non-JSON response body.',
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
      code = _text(decoded['code']);
      summary = _text(decoded['message']) ?? code ?? summary;
      detail = _text(decoded['description']) ?? '';
    }
    throw PowensApiException(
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
      throw PowensApiException(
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
      throw PowensApiException(
        statusCode: statusCode,
        summary: 'Invalid response',
        detail: '$context was not a JSON list.',
      );
    }
    return value.map((dynamic item) {
      if (item is! Map) {
        throw PowensApiException(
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
      throw PowensApiException(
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

/// A permanent Powens user: its id plus the token kept in memory for it.
class PowensUser {
  const PowensUser({required this.idUser, required this.authToken});

  final int idUser;
  final String authToken;
}
