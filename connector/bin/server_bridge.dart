import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:kalix_bank_connector/bridge_client.dart';
import 'package:kalix_bank_connector/bridge_normalizer.dart';

/// Standalone dart:io HTTP server backed by Bridge (bridgeapi.io) instead of
/// GoCardless or Powens.
///
/// Exposes the **same wire contract** as `server.dart`
/// (`/health`, `/institutions`, `/sessions`, `/accounts/{id}/...`): the
/// Flutter app (`RemoteBankConnector`) talks to whichever one is configured
/// as its connector URL and never needs to know which provider answers.
///
/// Bridge Connect redirects the holder's browser to `callback_url` with
/// `item_id`/`success`/`user_uuid` query params, but this connector detects
/// completion by polling `GET /v3/aggregation/accounts` for the session's
/// user instead — simpler than running a public callback endpoint, and the
/// same approach already used for Powens (DEC-035/DEC-037).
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
    client: BridgeClient(clientId: config.clientId, clientSecret: config.clientSecret),
  );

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
    'kalix_bank_connector (bridge) listening on '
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
    required this.userEmail,
    required this.callbackUrl,
    required this.port,
  });

  final String clientId;
  final String clientSecret;

  /// Bridge requires `user_email` on most connect-session creations. KALIX
  /// has no concept of an email for a local-only profile, so this is a
  /// fixed, operator-configured placeholder — never shown to the end user,
  /// never used to contact anyone.
  final String userEmail;
  final String? callbackUrl;
  final int port;

  factory _Config.fromEnvironment() {
    final env = Platform.environment;
    final clientId = env['BRIDGE_CLIENT_ID']?.trim() ?? '';
    final clientSecret = env['BRIDGE_CLIENT_SECRET']?.trim() ?? '';
    final userEmail = env['BRIDGE_USER_EMAIL']?.trim() ?? '';
    final callbackUrl = env['KALIX_REDIRECT_URL']?.trim();

    if (clientId.isEmpty) {
      throw const FormatException('BRIDGE_CLIENT_ID is required.');
    }
    if (clientSecret.isEmpty) {
      throw const FormatException('BRIDGE_CLIENT_SECRET is required.');
    }
    if (userEmail.isEmpty) {
      throw const FormatException(
        'BRIDGE_USER_EMAIL is required (Bridge requires it per connect '
        'session; use a fixed operator placeholder, e.g. '
        '"kalix-local@example.invalid" — it is never used to contact '
        'anyone).',
      );
    }

    final portText = env['PORT']?.trim() ?? '8082';
    final port = int.tryParse(portText);
    if (port == null || port < 1 || port > 65535) {
      throw const FormatException('PORT must be an integer between 1 and 65535.');
    }

    return _Config._(
      clientId: clientId,
      clientSecret: clientSecret,
      userEmail: userEmail,
      callbackUrl: (callbackUrl == null || callbackUrl.isEmpty) ? null : callbackUrl,
      port: port,
    );
  }
}

class _Session {
  _Session({required this.id, required this.user});

  final String id;
  BridgeUser user;
}

class _ConnectorApp {
  _ConnectorApp({required this.config, required this.client});

  final _Config config;
  final BridgeClient client;

  /// Per-process, in-memory only. A restart loses all sessions and tokens.
  final Map<String, _Session> _sessions = <String, _Session>{};

  /// accountId -> owning session, so `/accounts/{id}/...` knows which
  /// Bridge user/token to use.
  final Map<String, _Session> _accountOwners = <String, _Session>{};

  Future<void> handle(HttpRequest request) async {
    try {
      await _route(request);
    } on BridgeApiException catch (error) {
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
        'service': 'kalix_bank_connector-bridge',
      });
      return;
    }

    if (request.method == 'GET' && segments.length == 1 && segments[0] == 'institutions') {
      // Bridge Connect's own bank picker lists institutions; this connector
      // does not need to mirror `GET /v3/providers` for the webview flow.
      _writeJson(request, 200, <String, dynamic>{
        'country': _text(request.uri.queryParameters['country']) ?? 'FR',
        'institutions': <dynamic>[],
        'note':
            'Le répertoire de banques Bridge n’est pas rapatrié ici : le '
                'sélecteur de banque de la webview Bridge Connect s’affiche '
                'directement.',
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
        _sessions.remove(segments[1]);
        _accountOwners.removeWhere((_, owner) => owner.id == segments[1]);
        _writeJson(request, 200, <String, dynamic>{'deleted': true, 'sessionId': segments[1]});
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
    final externalUserId = 'kalix-${DateTime.now().microsecondsSinceEpoch}';
    await client.createUser(externalUserId: externalUserId);
    final user = await client.createUserToken(externalUserId: externalUserId);
    final url = await client.createConnectSessionUrl(
      user: user,
      userEmail: config.userEmail,
      callbackUrl: config.callbackUrl,
    );

    final sessionId = 'bridge-$externalUserId';
    _sessions[sessionId] = _Session(id: sessionId, user: user);

    _writeJson(request, 201, <String, dynamic>{
      'sessionId': sessionId,
      'requisitionId': sessionId,
      'link': url.toString(),
      'status': 'created',
      'expiresAt': user.expiresAt.toIso8601String(),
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

    if (session.user.isExpired) {
      session.user = await client.createUserToken(externalUserId: session.user.externalUserId);
    }

    final accounts = await client.listAccounts(user: session.user);
    for (final account in accounts) {
      final accountId = account['id']?.toString();
      if (accountId != null) {
        _accountOwners[accountId] = session;
      }
    }

    _writeJson(request, 200, <String, dynamic>{
      'status': accounts.isEmpty ? 'pending' : 'linked',
      'accounts': accounts.map((a) => a['id']?.toString()).whereType<String>().toList(),
      'rawStatus': null,
    });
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
                  'learns which Bridge user owns it.',
        },
      });
      return;
    }

    if (owner.user.isExpired) {
      owner.user = await client.createUserToken(externalUserId: owner.user.externalUserId);
    }

    final Object data = switch (resource) {
      'details' => await _details(owner, accountId),
      'balances' => await _details(owner, accountId, balances: true),
      'transactions' => await _transactions(owner, accountId, request),
      _ => throw StateError('Unreachable account resource'),
    };
    _writeJson(request, 200, data);
  }

  Future<Map<String, dynamic>> _details(
    _Session owner,
    String accountId, {
    bool balances = false,
  }) async {
    final accounts = await client.listAccounts(user: owner.user);
    final account = accounts.firstWhere(
      (a) => a['id']?.toString() == accountId,
      orElse: () => throw const BridgeApiException(
        statusCode: 404,
        summary: 'Not found',
        detail: 'Account id not found among this user\'s Bridge accounts.',
      ),
    );
    return balances ? normalizeBridgeBalances(account) : normalizeBridgeAccountDetails(account);
  }

  Future<Map<String, dynamic>> _transactions(
    _Session owner,
    String accountId,
    HttpRequest request,
  ) async {
    final transactions = await client.listTransactions(
      user: owner.user,
      accountId: accountId,
      minDate: _text(request.uri.queryParameters['date_from']),
      maxDate: _text(request.uri.queryParameters['date_to']),
    );
    return normalizeBridgeTransactionsWithMeta(transactions);
  }

  void _writeError(HttpRequest request, BridgeApiException error) {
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
