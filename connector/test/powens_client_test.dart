import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kalix_bank_connector/powens_client.dart';
import 'package:test/test.dart';

const String _domain = 'kalix-sandbox.biapi.pro';
const String _clientId = 'test-client-id-123';
const String _clientSecret = 'test-client-secret-456';

http.Response _json(int status, Object body) => http.Response(
      jsonEncode(body),
      status,
      headers: <String, String>{'content-type': 'application/json'},
    );

void main() {
  group('PowensClient', () {
    test('POST /auth/init creates a permanent user from form-encoded credentials',
        () async {
      late http.Request captured;
      final client = PowensClient(
        domain: _domain,
        client: MockClient((http.Request request) async {
          captured = request;
          return _json(200, <String, dynamic>{
            'auth_token': 'permanent-token-abc',
            'type': 'permanent',
            'id_user': 42,
            'expires_in': null,
          });
        }),
      );

      final user = await client.createUser(
        clientId: _clientId,
        clientSecret: _clientSecret,
      );

      expect(captured.method, 'POST');
      expect(captured.url.host, _domain);
      expect(captured.url.path, '/2.0/auth/init');
      expect(captured.headers.containsKey('authorization'), isFalse);
      expect(
        captured.headers['content-type'],
        contains('application/x-www-form-urlencoded'),
      );
      expect(
        Uri.splitQueryString(captured.body),
        <String, String>{'client_id': _clientId, 'client_secret': _clientSecret},
      );
      expect(user.idUser, 42);
      expect(user.authToken, 'permanent-token-abc');
    });

    test('createUser rejects empty credentials without a network call', () async {
      final client = PowensClient(
        domain: _domain,
        client: MockClient((http.Request request) async {
          fail('No request should be sent for empty credentials.');
        }),
      );

      expect(
        () => client.createUser(clientId: '', clientSecret: _clientSecret),
        throwsA(isA<PowensApiException>()),
      );
    });

    test('GET /auth/token/code sends the Bearer token and returns the code', () async {
      late http.Request captured;
      final client = PowensClient(
        domain: _domain,
        client: MockClient((http.Request request) async {
          captured = request;
          return _json(200, <String, dynamic>{
            'code': 'temp-code-xyz',
            'type': 'temporary',
            'access': 'standard',
            'expires_in': 1800,
          });
        }),
      );

      final code = await client.createTemporaryCode('permanent-token-abc');

      expect(captured.method, 'GET');
      expect(captured.url.path, '/2.0/auth/token/code');
      expect(captured.headers['authorization'], 'Bearer permanent-token-abc');
      expect(code, 'temp-code-xyz');
    });

    test('buildConnectWebviewUrl produces the documented query parameters', () {
      final client = PowensClient(domain: _domain);
      final url = client.buildConnectWebviewUrl(
        clientId: _clientId,
        redirectUri: 'https://app.example.com/powens/callback',
        temporaryCode: 'temp-code-xyz',
        institutionId: 'connector-uuid-1',
        state: 'session-1',
      );

      expect(url.host, 'webview.powens.com');
      expect(url.path, '/fr/connect');
      expect(url.queryParameters['domain'], _domain);
      expect(url.queryParameters['client_id'], _clientId);
      expect(url.queryParameters['redirect_uri'], 'https://app.example.com/powens/callback');
      expect(url.queryParameters['code'], 'temp-code-xyz');
      expect(url.queryParameters['connector_uuid'], 'connector-uuid-1');
      expect(url.queryParameters['state'], 'session-1');
    });

    test('GET /users/{id}/connections sends the user token and parses the list',
        () async {
      late http.Request captured;
      final client = PowensClient(
        domain: _domain,
        client: MockClient((http.Request request) async {
          captured = request;
          return _json(200, <String, dynamic>{
            'connections': <dynamic>[
              <String, dynamic>{'id': 7, 'id_user': 42, 'state': null},
            ],
          });
        }),
      );

      final connections = await client.listConnections(idUser: 42, authToken: 'tok');

      expect(captured.method, 'GET');
      expect(captured.url.path, '/2.0/users/42/connections');
      expect(captured.headers['authorization'], 'Bearer tok');
      expect(connections, hasLength(1));
      expect(connections.first['id'], 7);
      expect(connections.first['state'], isNull);
    });

    test('DELETE /users/{id}/connections/{id} sends the user token', () async {
      late http.Request captured;
      final client = PowensClient(
        domain: _domain,
        client: MockClient((http.Request request) async {
          captured = request;
          return http.Response('', 204);
        }),
      );

      await client.deleteConnection(idUser: 42, connectionId: 7, authToken: 'tok');

      expect(captured.method, 'DELETE');
      expect(captured.url.path, '/2.0/users/42/connections/7');
      expect(captured.headers['authorization'], 'Bearer tok');
    });

    test('GET /users/{id}/accounts and /accounts/{id}/transactions use documented paths',
        () async {
      final requests = <http.Request>[];
      final client = PowensClient(
        domain: _domain,
        client: MockClient((http.Request request) async {
          requests.add(request);
          if (request.url.path == '/2.0/users/42/accounts') {
            return _json(200, <String, dynamic>{
              'accounts': <dynamic>[
                <String, dynamic>{'id': 100, 'iban': 'FR7612345'},
              ],
            });
          }
          return _json(200, <String, dynamic>{
            'transactions': <dynamic>[
              <String, dynamic>{'id': 1, 'value': '-45.00', 'wording': 'Courses'},
            ],
          });
        }),
      );

      final accounts = await client.listAccounts(idUser: 42, authToken: 'tok');
      final transactions = await client.getAccountTransactions(
        idUser: 42,
        accountId: '100',
        authToken: 'tok',
        minDate: '2026-12-01',
      );

      expect(accounts, hasLength(1));
      expect(accounts.first['iban'], 'FR7612345');
      expect(requests[1].url.path, '/2.0/users/42/accounts/100/transactions');
      expect(requests[1].url.queryParameters['min_date'], '2026-12-01');
      expect(requests[1].url.queryParameters['limit'], '1000');
      expect(transactions, hasLength(1));
      expect(transactions.first['wording'], 'Courses');
    });

    test('400/401/429/503 map to typed errors with scrubbed details', () async {
      Future<void> expectStatus(int status, Object body) async {
        final client = PowensClient(
          domain: _domain,
          client: MockClient((http.Request request) async => _json(status, body)),
        );
        try {
          await client.createUser(clientId: _clientId, clientSecret: _clientSecret);
          fail('Expected a PowensApiException for status $status');
        } on PowensApiException catch (e) {
          expect(e.statusCode, status);
          expect(e.summary, isNot(contains(_clientSecret)));
          expect(e.detail, isNot(contains(_clientSecret)));
        }
      }

      await expectStatus(400, <String, dynamic>{
        'code': 'invalid_parameters',
        'message': 'invalid_parameters',
        'description': 'client_secret test-client-secret-456 rejected',
      });
      await expectStatus(401, <String, dynamic>{'code': 'invalid_credentials'});
      await expectStatus(429, <String, dynamic>{});
      await expectStatus(503, <String, dynamic>{});
    });

    test('a non-JSON or empty body throws a typed invalid-response error', () async {
      final client = PowensClient(
        domain: _domain,
        client: MockClient((http.Request request) async => http.Response('', 200)),
      );
      await expectLater(
        client.createUser(clientId: _clientId, clientSecret: _clientSecret),
        throwsA(isA<PowensApiException>()),
      );
    });
  });
}
