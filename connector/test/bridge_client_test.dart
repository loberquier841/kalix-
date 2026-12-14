import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kalix_bank_connector/bridge_client.dart';
import 'package:test/test.dart';

const String _clientId = 'test-client-id-123';
const String _clientSecret = 'test-client-secret-456';

http.Response _json(int status, Object body) => http.Response(
      jsonEncode(body),
      status,
      headers: <String, String>{'content-type': 'application/json'},
    );

void main() {
  group('BridgeClient', () {
    test('rejects empty credentials without a network call', () {
      expect(
        () => BridgeClient(
          clientId: '',
          clientSecret: _clientSecret,
          client: MockClient((http.Request request) async {
            fail('No request should be sent for empty credentials.');
          }),
        ),
        throwsA(isA<BridgeApiException>()),
      );
    });

    test('POST /v3/aggregation/users sends Client-Id/Client-Secret/Bridge-Version headers',
        () async {
      late http.Request captured;
      final client = BridgeClient(
        clientId: _clientId,
        clientSecret: _clientSecret,
        client: MockClient((http.Request request) async {
          captured = request;
          return _json(200, <String, dynamic>{'uuid': 'user-uuid-1'});
        }),
      );

      final uuid = await client.createUser(externalUserId: 'kalix-1');

      expect(captured.method, 'POST');
      expect(captured.url.host, 'api.bridgeapi.io');
      expect(captured.url.path, '/v3/aggregation/users');
      expect(captured.headers['client-id'], _clientId);
      expect(captured.headers['client-secret'], _clientSecret);
      expect(captured.headers['bridge-version'], BridgeClient.apiVersion);
      expect(jsonDecode(captured.body), <String, dynamic>{'external_user_id': 'kalix-1'});
      expect(uuid, 'user-uuid-1');
    });

    test('POST /v3/aggregation/authorization/token returns a BridgeUser', () async {
      final client = BridgeClient(
        clientId: _clientId,
        clientSecret: _clientSecret,
        client: MockClient((http.Request request) async {
          return _json(200, <String, dynamic>{
            'access_token': 'token-abc',
            'expires_at': '2099-01-01T00:00:00.000Z',
            'user': <String, dynamic>{'uuid': 'user-uuid-1', 'external_user_id': 'kalix-1'},
          });
        }),
      );

      final user = await client.createUserToken(externalUserId: 'kalix-1');

      expect(user.accessToken, 'token-abc');
      expect(user.uuid, 'user-uuid-1');
      expect(user.externalUserId, 'kalix-1');
      expect(user.isExpired, isFalse);
    });

    test('BridgeUser.isExpired is true once expires_at is in the past', () async {
      final client = BridgeClient(
        clientId: _clientId,
        clientSecret: _clientSecret,
        client: MockClient((http.Request request) async {
          return _json(200, <String, dynamic>{
            'access_token': 'token-abc',
            'expires_at': '2000-01-01T00:00:00.000Z',
            'user': <String, dynamic>{'uuid': 'user-uuid-1'},
          });
        }),
      );

      final user = await client.createUserToken(externalUserId: 'kalix-1');

      expect(user.isExpired, isTrue);
    });

    test('POST /v3/aggregation/connect-sessions sends the Bearer token and returns the url',
        () async {
      late http.Request captured;
      final client = BridgeClient(
        clientId: _clientId,
        clientSecret: _clientSecret,
        client: MockClient((http.Request request) async {
          captured = request;
          return _json(200, <String, dynamic>{
            'id': 'session-id-1',
            'url': 'https://connect.bridgeapi.io/session/abc',
          });
        }),
      );
      final user = BridgeUser(
        uuid: 'user-uuid-1',
        externalUserId: 'kalix-1',
        accessToken: 'token-abc',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      );

      final url = await client.createConnectSessionUrl(
        user: user,
        userEmail: 'kalix-local@example.invalid',
        callbackUrl: 'https://app.example.com/callback',
      );

      expect(captured.url.path, '/v3/aggregation/connect-sessions');
      expect(captured.headers['authorization'], 'Bearer token-abc');
      final sentBody = jsonDecode(captured.body) as Map;
      expect(sentBody['user_email'], 'kalix-local@example.invalid');
      expect(sentBody['callback_url'], 'https://app.example.com/callback');
      expect(sentBody['account_types'], 'all');
      expect(url.toString(), 'https://connect.bridgeapi.io/session/abc');
    });

    test('GET /v3/aggregation/accounts follows pagination.next_uri until null', () async {
      var call = 0;
      final client = BridgeClient(
        clientId: _clientId,
        clientSecret: _clientSecret,
        client: MockClient((http.Request request) async {
          call++;
          if (call == 1) {
            expect(request.url.path, '/v3/aggregation/accounts');
            return _json(200, <String, dynamic>{
              'resources': <dynamic>[
                <String, dynamic>{'id': 1, 'name': 'Compte 1'},
              ],
              'pagination': <String, dynamic>{
                'next_uri': '/v3/aggregation/accounts?cursor=abc',
              },
            });
          }
          expect(request.url.path, '/v3/aggregation/accounts');
          expect(request.url.queryParameters['cursor'], 'abc');
          return _json(200, <String, dynamic>{
            'resources': <dynamic>[
              <String, dynamic>{'id': 2, 'name': 'Compte 2'},
            ],
            'pagination': <String, dynamic>{'next_uri': null},
          });
        }),
      );
      final user = BridgeUser(
        uuid: 'u',
        externalUserId: 'kalix-1',
        accessToken: 'token-abc',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      );

      final accounts = await client.listAccounts(user: user);

      expect(call, 2);
      expect(accounts.map((a) => a['id']).toList(), <int>[1, 2]);
    });

    test('an error response is decoded from errors[0] and credentials are scrubbed', () async {
      final client = BridgeClient(
        clientId: _clientId,
        clientSecret: _clientSecret,
        client: MockClient((http.Request request) async {
          return _json(401, <String, dynamic>{
            'errors': <dynamic>[
              <String, dynamic>{
                'code': 'invalid_client_credentials',
                'message': 'Invalid $_clientSecret supplied',
              },
            ],
          });
        }),
      );

      try {
        await client.createUser(externalUserId: 'kalix-1');
        fail('Expected a BridgeApiException');
      } on BridgeApiException catch (error) {
        expect(error.statusCode, 401);
        expect(error.code, 'invalid_client_credentials');
        expect(error.summary, isNot(contains(_clientSecret)));
        expect(error.summary, contains('[REDACTED]'));
      }
    });
  });
}
