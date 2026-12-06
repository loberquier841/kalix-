import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:kalix_gocardless_connector/gocardless_client.dart';
import 'package:kalix_gocardless_connector/normalizer.dart';

/// Standalone dart:io HTTP server. No Flutter, no persistence.
///
/// Configuration comes exclusively from Platform.environment. Tokens live only
/// inside the GoCardlessClient instance for the lifetime of this process.
Future<void> main() async {
  late final _Config config;
  try {
    config = _Config.fromEnvironment();
  } catch (error) {
    stderr.writeln('Configuration error: ${_safeErrorMessage(error)}');
    exitCode = 64;
    return;
  }

  final app = _ConnectorApp(
    config: config,
    client: GoCardlessClient(baseUrl: config.baseUrl),
  );

  HttpServer server;
  try {
    // Loopback only: production deployments put this behind an authenticating
    // TLS reverse proxy (see README.md).
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, config.port);
  } catch (error) {
    stderr.writeln('Unable to bind server: ${_safeErrorMessage(error)}');
    exitCode = 74;
    return;
  }

  stderr.writeln(
    'kalix_gocardless_connector listening on '
    'http://127.0.0.1:${server.port} (loopback only)',
  );

  await for (final request in server) {
    unawaited(app.handle(request));
  }
}

class _Config {
  _Config._({
    required this.secretId,
    required this.secretKey,
    required this.redirectUrl,
    required this.baseUrl,
    required this.port,
  });

  final String secretId;
  final String secretKey;
  final String redirectUrl;
  final String baseUrl;
  final int port;

  factory _Config.fromEnvironment() {
    final env = Platform.environment;
    final secretId = env['GOCARDLESS_SECRET_ID']?.trim() ?? '';
    final secretKey = env['GOCARDLESS_SECRET_KEY']?.trim() ?? '';
    final redirectUrl = env['KALIX_REDIRECT_URL']?.trim() ?? '';
    final baseUrl = env['GOCARDLESS_BASE_URL']?.trim() ??
        defaultGoCardlessBaseUrl;

    if (secretId.isEmpty) {
      throw const FormatException('GOCARDLESS_SECRET_ID is required.');
    }
    if (secretKey.isEmpty) {
      throw const FormatException('GOCARDLESS_SECRET_KEY is required.');
    }
    if (redirectUrl.isEmpty) {
      throw const FormatException('KALIX_REDIRECT_URL is required.');
    }

    Uri redirect;
    try {
      redirect = Uri.parse(redirectUrl);
    } on FormatException {
      throw const FormatException('KALIX_REDIRECT_URL is not a valid URI.');
    }
    final host = redirect.host.toLowerCase();
    final isLocal = host == 'localhost' || host == '127.0.0.1' || host == '::1';
    if (redirect.scheme != 'https' &&
        !(redirect.scheme == 'http' && isLocal)) {
      throw const FormatException(
        'KALIX_REDIRECT_URL must use https, except for localhost http URLs.',
      );
    }

    final portText = env['PORT']?.trim() ?? '8080';
    final port = int.tryParse(portText);
    if (port == null || port < 1 || port > 65535) {
      throw const FormatException('PORT must be an integer between 1 and 65535.');
    }
    if (baseUrl.isEmpty) {
      throw const FormatException('GOCARDLESS_BASE_URL must not be empty.');
    }

    return _Config._(
      secretId: secretId,
      secretKey: secretKey,
      redirectUrl: redirectUrl,
      baseUrl: baseUrl,
      port: port,
    );
  }
}

class _Session {
  _Session({
    required this.id,
    required this.requisitionId,
    required this.institutionId,
    required this.link,
    required this.status,
    required this.expiresAt,
  });

  final String id;
  final String requisitionId;
  final String institutionId;
  final String link;
  final String status;
  final String expiresAt;
}

class _ConnectorApp {
  _ConnectorApp({required this.config, required this.client});

  final _Config config;
  final GoCardlessClient client;

  /// Per-process, in-memory only. A restart loses all sessions and tokens.
  final Map<String, _Session> _sessions = <String, _Session>{};

  Future<void> handle(HttpRequest request) async {
    try {
      await _route(request);
    } on GoCardlessApiException catch (error) {
      _writeError(request, error);
    } catch (_) {
      _writeJson(request, 500, <String, dynamic>{
        'error': <String, dynamic>{
          'status': 500,
          'summary': 'Internal server error',
          'detail': 'The connector could not complete the request.',
        },
      });
    }
  }

  Future<void> _route(HttpRequest request) async {
    final segments = request.uri.path
        .split('/')
        .where((String part) => part.isNotEmpty)
        .toList();

    if (request.method == 'GET' && segments.length == 1 && segments[0] == 'health') {
      _writeJson(request, 200, <String, dynamic>{
        'status': 'ok',
        'service': 'kalix_gocardless_connector',
      });
      return;
    }

    if (request.method == 'GET' && segments.length == 1 && segments[0] == 'institutions') {
      final country = _text(request.uri.queryParameters['country']) ?? 'FR';
      await _ensureToken();
      final institutions = await client.listInstitutions(country: country);
      _writeJson(request, 200, <String, dynamic>{
        'country': country,
        'institutions': institutions,
      });
      return;
    }

    if (request.method == 'POST' && segments.length == 1 && segments[0] == 'sessions') {
      await _createSession(request);
      return;
    }

    if (segments.length == 2 && segments[0] == 'sessions') {
      if (request.method == 'GET') {
        await _getSession(request, segments[1]);
        return;
      }
      if (request.method == 'DELETE') {
        await _deleteSession(request, segments[1]);
        return;
      }
    }

    if (request.method == 'GET' &&
        segments.length == 3 &&
        segments[0] == 'accounts') {
      await _getAccount(request, segments[1], segments[2]);
      return;
    }

    request.response.headers.set('Allow', 'GET, POST, DELETE');
    _writeJson(request, 405, <String, dynamic>{
      'error': <String, dynamic>{
        'status': 405,
        'summary': 'Method not allowed',
        'detail': 'No endpoint matches this method and path.',
      },
    });
  }

  Future<void> _createSession(HttpRequest request) async {
    final body = await _readJsonObject(request);
    final institutionId = _requireString(body, 'institutionId');
    final reference = _text(body['reference']) ??
        'kalix-${DateTime.now().millisecondsSinceEpoch}';

    await _ensureToken();
    final agreement = await client.createEndUserAgreement(
      institutionId: institutionId,
    );
    final agreementId = _requireString(agreement, 'id');
    final requisition = await client.createRequisition(
      redirect: config.redirectUrl,
      institutionId: institutionId,
      reference: reference,
      agreement: agreementId,
    );
    final requisitionId = _requireString(requisition, 'id');
    final link = _requireString(requisition, 'link');
    final status = _requireString(requisition, 'status');

    final expiresAt = _deriveExpiry(agreement);
    _sessions[requisitionId] = _Session(
      id: requisitionId,
      requisitionId: requisitionId,
      institutionId: institutionId,
      link: link,
      status: status,
      expiresAt: expiresAt,
    );

    _writeJson(request, 201, <String, dynamic>{
      'sessionId': requisitionId,
      'requisitionId': requisitionId,
      'link': link,
      'status': status,
      'expiresAt': expiresAt,
    });
  }

  Future<void> _getSession(HttpRequest request, String sessionId) async {
    final session = _findSession(sessionId);
    if (session == null) {
      _writeJson(request, 404, <String, dynamic>{
        'error': <String, dynamic>{
          'status': 404,
          'summary': 'Not found',
          'detail': 'Unknown session id.',
        },
      });
      return;
    }

    await _ensureToken();
    final requisition = await client.getRequisition(session.requisitionId);
    final rawStatus = _text(requisition['status']);
    final accounts = requisition['accounts'];
    _writeJson(request, 200, <String, dynamic>{
      'status': rawStatus?.toLowerCase() ?? 'unknown',
      'accounts': accounts is List ? accounts : <dynamic>[],
      'rawStatus': rawStatus,
    });
  }

  Future<void> _deleteSession(HttpRequest request, String sessionId) async {
    final session = _findSession(sessionId);
    if (session == null) {
      _writeJson(request, 404, <String, dynamic>{
        'error': <String, dynamic>{
          'status': 404,
          'summary': 'Not found',
          'detail': 'Unknown session id.',
        },
      });
      return;
    }

    await _ensureToken();
    await client.deleteRequisition(session.requisitionId);
    _sessions.remove(sessionId);
    _writeJson(request, 200, <String, dynamic>{
      'deleted': true,
      'sessionId': sessionId,
    });
  }

  Future<void> _getAccount(
    HttpRequest request,
    String accountId,
    String resource,
  ) async {
    if (resource != 'details' && resource != 'balances' && resource != 'transactions') {
      _writeJson(request, 404, <String, dynamic>{
        'error': <String, dynamic>{
          'status': 404,
          'summary': 'Not found',
          'detail': 'Unknown account resource.',
        },
      });
      return;
    }

    await _ensureToken();
    final Object data = switch (resource) {
      'details' => normalizeAccountDetails(
          await client.getAccountDetails(accountId),
        ),
      'balances' => normalizeBalances(
          await client.getAccountBalances(accountId),
        ),
      'transactions' => normalizeTransactionsWithMeta(
          await client.getAccountTransactions(
            accountId,
            dateFrom: _text(request.uri.queryParameters['date_from']),
            dateTo: _text(request.uri.queryParameters['date_to']),
          ),
        ),
      _ => throw StateError('Unreachable account resource'),
    };
    _writeJson(request, 200, data);
  }

  _Session? _findSession(String sessionId) {
    final direct = _sessions[sessionId];
    if (direct != null) {
      return direct;
    }
    for (final session in _sessions.values) {
      if (session.requisitionId == sessionId) {
        return session;
      }
    }
    return null;
  }

  Future<void> _ensureToken() async {
    if (!client.hasAccessToken) {
      await client.obtainTokenPair(
        secretId: config.secretId,
        secretKey: config.secretKey,
      );
      return;
    }
    await client.ensureValidToken();
  }

  String _deriveExpiry(Map<String, dynamic> agreement) {
    final daysValue = agreement['access_valid_for_days'];
    final days = daysValue is int && daysValue > 0 ? daysValue : 90;
    final createdText = _text(agreement['created']);
    final created = DateTime.tryParse(createdText ?? '') ?? DateTime.now();
    // Local estimate: GoCardless does not return an absolute requisition expiry.
    return created.add(Duration(days: days)).toUtc().toIso8601String();
  }

  Future<Map<String, dynamic>> _readJsonObject(HttpRequest request) async {
    final length = request.contentLength;
    if (length > 64 * 1024) {
      throw const GoCardlessApiException(
        statusCode: 413,
        summary: 'Payload too large',
        detail: 'Request body must be at most 64 KiB.',
      );
    }
    final body = await utf8.decoder.bind(request).join();
    if (body.trim().isEmpty) {
      return <String, dynamic>{};
    }
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw const GoCardlessApiException(
        statusCode: 400,
        summary: 'Bad request',
        detail: 'Request body must be valid JSON.',
      );
    }
    if (decoded is! Map) {
      throw const GoCardlessApiException(
        statusCode: 400,
        summary: 'Bad request',
        detail: 'Request body must be a JSON object.',
      );
    }
    final result = <String, dynamic>{};
    for (final entry in decoded.entries) {
      result[entry.key.toString()] = entry.value;
    }
    return result;
  }

  String _requireString(Map<String, dynamic> json, String key) {
    final value = _text(json[key]);
    if (value == null) {
      throw GoCardlessApiException(
        statusCode: 400,
        summary: 'Bad request',
        detail: 'Missing or empty "$key" in request or GoCardless response.',
      );
    }
    return value;
  }

  void _writeError(HttpRequest request, GoCardlessApiException error) {
    final status = error.statusCode == 0
        ? 503
        : (error.statusCode >= 400 && error.statusCode <= 599
            ? error.statusCode
            : 502);
    _writeJson(request, status, <String, dynamic>{
      'error': <String, dynamic>{
        'status': status,
        'summary': error.summary,
        'detail': error.detail,
      },
    });
  }

  void _writeJson(HttpRequest request, int status, Object body) {
    final response = request.response;
    response.headers.contentType = ContentType.json;
    // CORS headers are intentionally NOT emitted. Same-origin only by default.
    response.statusCode = status;
    response.write(jsonEncode(body));
    response.close();
  }

  String? _text(Object? value) {
    if (value is String) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    return null;
  }
}

String _safeErrorMessage(Object error) {
  final text = error.toString();
  // Configuration errors never contain secret values, but keep output terse.
  return text.length > 200 ? text.substring(0, 200) : text;
}
