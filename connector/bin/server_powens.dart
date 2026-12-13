import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:kalix_bank_connector/powens_client.dart';
import 'package:kalix_bank_connector/powens_normalizer.dart';

/// Standalone dart:io HTTP server backed by Powens instead of GoCardless.
///
/// Exposes the **same wire contract** as `server.dart`
/// (`/health`, `/institutions`, `/sessions`, `/accounts/{id}/...`): the
/// Flutter app (`RemoteBankConnector`) talks to whichever one is configured
/// as its connector URL and never needs to know which provider answers.
///
/// Powens' webview connect flow does not return control to this process —
/// the holder's browser is redirected straight to `KALIX_REDIRECT_URL`. This
/// connector works around that by always creating a *permanent* Powens user
/// up front (`/auth/init` with client_id+client_secret) before building the
/// webview URL, so completion can be detected by polling
/// `GET /users/{id}/connections` instead of depending on the callback's
/// query parameters.
Future<void> main() async {
  late final _Config config;
  try {
    config = _Config.fromEnvironment();
  } catch (error) {
    stderr.writeln('Configuration error: ${_safeErrorMessage(error)}');
    exitCode = 64;
    return;
  }

  final app = _ConnectorApp(config: config, client: PowensClient(domain: config.domain));

  HttpServer server;
  try {
    // Loopback only: production deployments put this behind an
    // authenticating TLS reverse proxy (see README.md).
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, config.port);
  } catch (error) {
    stderr.writeln('Unable to bind server: ${_safeErrorMessage(error)}');
    exitCode = 74;
    return;
  }

  stderr.writeln(
    'kalix_bank_connector (powens) listening on '
    'http://127.0.0.1:${server.port} (loopback only)',
  );

  await for (final request in server) {
    unawaited(app.handle(request));
  }
}

class _Config {
  _Config._({
    required this.clientId,
    required this.clientSecret,
    required this.redirectUrl,
    required this.domain,
    required this.port,
  });

  final String clientId;
  final String clientSecret;
  final String redirectUrl;
  final String domain;
  final int port;

  factory _Config.fromEnvironment() {
    final env = Platform.environment;
    final clientId = env['POWENS_CLIENT_ID']?.trim() ?? '';
    final clientSecret = env['POWENS_CLIENT_SECRET']?.trim() ?? '';
    final redirectUrl = env['KALIX_REDIRECT_URL']?.trim() ?? '';
    final domain = env['POWENS_DOMAIN']?.trim() ?? '';

    if (clientId.isEmpty) {
      throw const FormatException('POWENS_CLIENT_ID is required.');
    }
    if (clientSecret.isEmpty) {
      throw const FormatException('POWENS_CLIENT_SECRET is required.');
    }
    if (domain.isEmpty) {
      throw const FormatException(
        'POWENS_DOMAIN is required (e.g. "kalix-sandbox.biapi.pro").',
      );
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
    if (redirect.scheme != 'https' && !(redirect.scheme == 'http' && isLocal)) {
      throw const FormatException(
        'KALIX_REDIRECT_URL must use https, except for localhost http URLs.',
      );
    }

    final portText = env['PORT']?.trim() ?? '8081';
    final port = int.tryParse(portText);
    if (port == null || port < 1 || port > 65535) {
      throw const FormatException('PORT must be an integer between 1 and 65535.');
    }

    return _Config._(
      clientId: clientId,
      clientSecret: clientSecret,
      redirectUrl: redirectUrl,
      domain: domain,
      port: port,
    );
  }
}

class _Session {
  _Session({
    required this.id,
    required this.idUser,
    required this.authToken,
    required this.institutionId,
    required this.link,
  });

  final String id;
  final int idUser;
  final String authToken;
  final String institutionId;
  final String link;
}

class _ConnectorApp {
  _ConnectorApp({required this.config, required this.client});

  final _Config config;
  final PowensClient client;

  /// Per-process, in-memory only. A restart loses all sessions and tokens.
  final Map<String, _Session> _sessions = <String, _Session>{};

  /// accountId -> owning session, so `/accounts/{id}/...` knows which
  /// Powens user/token to use (Powens account ids are scoped per user).
  final Map<String, _Session> _accountOwners = <String, _Session>{};

  Future<void> handle(HttpRequest request) async {
    try {
      await _route(request);
    } on PowensApiException catch (error) {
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
    final segments =
        request.uri.path.split('/').where((String part) => part.isNotEmpty).toList();

    if (request.method == 'GET' && segments.length == 1 && segments[0] == 'health') {
      _writeJson(request, 200, <String, dynamic>{
        'status': 'ok',
        'service': 'kalix_bank_connector-powens',
      });
      return;
    }

    if (request.method == 'GET' && segments.length == 1 && segments[0] == 'institutions') {
      // Powens' bank directory (`GET /connectors/`) requires no end-user
      // token but is not part of this first version: the webview's own
      // picker already lists banks when no `connector_uuid` is given.
      _writeJson(request, 200, <String, dynamic>{
        'country': _text(request.uri.queryParameters['country']) ?? 'FR',
        'institutions': <dynamic>[],
        'note':
            'Le répertoire de banques Powens n’est pas encore rapatrié ici : laisser '
                'institutionId vide pour que le sélecteur de banque de la webview '
                'Powens s’affiche.',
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

    if (request.method == 'GET' && segments.length == 3 && segments[0] == 'accounts') {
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
    final institutionId = _text(body['institutionId']) ?? '';

    final user = await client.createUser(
      clientId: config.clientId,
      clientSecret: config.clientSecret,
    );
    final code = await client.createTemporaryCode(user.authToken);
    final link = client.buildConnectWebviewUrl(
      clientId: config.clientId,
      redirectUri: config.redirectUrl,
      temporaryCode: code,
      institutionId: institutionId,
    );

    final sessionId = 'powens-${user.idUser}-${DateTime.now().microsecondsSinceEpoch}';
    _sessions[sessionId] = _Session(
      id: sessionId,
      idUser: user.idUser,
      authToken: user.authToken,
      institutionId: institutionId,
      link: link.toString(),
    );

    _writeJson(request, 201, <String, dynamic>{
      'sessionId': sessionId,
      'requisitionId': sessionId,
      'link': link.toString(),
      'status': 'created',
      // Powens does not return an absolute code/user expiry here; the
      // temporary code itself expires in 30 minutes (API default).
      'expiresAt':
          DateTime.now().toUtc().add(const Duration(minutes: 30)).toIso8601String(),
    });
  }

  Future<void> _getSession(HttpRequest request, String sessionId) async {
    final session = _sessions[sessionId];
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

    final connections = await client.listConnections(
      idUser: session.idUser,
      authToken: session.authToken,
    );
    if (connections.isEmpty) {
      _writeJson(request, 200, <String, dynamic>{
        'status': 'pending',
        'accounts': <dynamic>[],
        'rawStatus': null,
      });
      return;
    }

    final connection = connections.first;
    final state = _text(connection['state']);
    final accounts = await client.listAccounts(
      idUser: session.idUser,
      authToken: session.authToken,
    );
    for (final account in accounts) {
      final accountId = account['id']?.toString();
      if (accountId != null) {
        _accountOwners[accountId] = session;
      }
    }

    _writeJson(request, 200, <String, dynamic>{
      // state is null on a successful Powens sync (documented behaviour).
      'status': state == null ? 'linked' : 'error',
      'accounts': accounts.map((a) => a['id']?.toString()).whereType<String>().toList(),
      'rawStatus': state,
    });
  }

  Future<void> _deleteSession(HttpRequest request, String sessionId) async {
    final session = _sessions[sessionId];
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

    final connections = await client.listConnections(
      idUser: session.idUser,
      authToken: session.authToken,
    );
    for (final connection in connections) {
      final connectionId = connection['id'];
      if (connectionId is int) {
        await client.deleteConnection(
          idUser: session.idUser,
          connectionId: connectionId,
          authToken: session.authToken,
        );
      }
    }
    _sessions.remove(sessionId);
    _accountOwners.removeWhere((_, owner) => owner.id == sessionId);
    _writeJson(request, 200, <String, dynamic>{'deleted': true, 'sessionId': sessionId});
  }

  Future<void> _getAccount(HttpRequest request, String accountId, String resource) async {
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

    final owner = _accountOwners[accountId];
    if (owner == null) {
      _writeJson(request, 404, <String, dynamic>{
        'error': <String, dynamic>{
          'status': 404,
          'summary': 'Not found',
          'detail':
              'Unknown account id. Call GET /sessions/{id} first so this connector '
                  'learns which Powens user owns it.',
        },
      });
      return;
    }

    final account = await client.getAccount(
      idUser: owner.idUser,
      accountId: accountId,
      authToken: owner.authToken,
    );

    final Object data = switch (resource) {
      'details' => normalizePowensAccountDetails(account),
      'balances' => normalizePowensBalances(account),
      'transactions' => await _transactions(owner, accountId, account, request),
      _ => throw StateError('Unreachable account resource'),
    };
    _writeJson(request, 200, data);
  }

  Future<Map<String, dynamic>> _transactions(
    _Session owner,
    String accountId,
    Map<String, dynamic> account,
    HttpRequest request,
  ) async {
    final currencyMap = account['currency'];
    final currency = currencyMap is Map
        ? _text(currencyMap['id']) ?? _text(currencyMap['code'])
        : _text(currencyMap);
    final transactions = await client.getAccountTransactions(
      idUser: owner.idUser,
      accountId: accountId,
      authToken: owner.authToken,
      minDate: _text(request.uri.queryParameters['date_from']),
      maxDate: _text(request.uri.queryParameters['date_to']),
    );
    return normalizePowensTransactionsWithMeta(transactions, currency: currency);
  }

  Future<Map<String, dynamic>> _readJsonObject(HttpRequest request) async {
    final length = request.contentLength;
    if (length > 64 * 1024) {
      throw const PowensApiException(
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
      throw const PowensApiException(
        statusCode: 400,
        summary: 'Bad request',
        detail: 'Request body must be valid JSON.',
      );
    }
    if (decoded is! Map) {
      throw const PowensApiException(
        statusCode: 400,
        summary: 'Bad request',
        detail: 'Request body must be a JSON object.',
      );
    }
    return decoded.map((key, value) => MapEntry(key.toString(), value));
  }

  void _writeError(HttpRequest request, PowensApiException error) {
    final status = error.statusCode == 0
        ? 503
        : (error.statusCode >= 400 && error.statusCode <= 599 ? error.statusCode : 502);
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
    // CORS headers are intentionally NOT emitted: same-origin only.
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
  return text.length > 200 ? text.substring(0, 200) : text;
}
