import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kalix_gocardless_connector/gocardless_client.dart';
import 'package:kalix_gocardless_connector/normalizer.dart';
import 'package:test/test.dart';

const String _secretId = 'test-secret-id-123';
const String _secretKey = 'test-secret-key-456';

http.Response _json(int status, Object body) => http.Response(
      jsonEncode(body),
      status,
      headers: <String, String>{'content-type': 'application/json'},
    );

Map<String, dynamic> _tokenPayload() => <String, dynamic>{
      'access': 'access-token-789',
      'access_expires': 86400,
      'refresh': 'refresh-token-abc',
      'refresh_expires': 604800,
    };

void main() {
  group('GoCardlessClient', () {
    test('POST /token/new exchanges credentials without Authorization', () async {
      late http.Request captured;
      final client = GoCardlessClient(
        client: MockClient((http.Request request) async {
          captured = request;
          return _json(200, _tokenPayload());
        }),
      );

      final pair = await client.obtainTokenPair(
        secretId: _secretId,
        secretKey: _secretKey,
      );

      expect(captured.method, 'POST');
      expect(captured.url.path, '/api/v2/token/new/');
      expect(captured.headers.containsKey('authorization'), isFalse);
      expect(
        jsonDecode(captured.body) as Map<String, dynamic>,
        <String, dynamic>{'secret_id': _secretId, 'secret_key': _secretKey},
      );
      expect(pair.accessToken, 'access-token-789');
      expect(pair.refreshToken, 'refresh-token-abc');
      expect(pair.accessExpires, 86400);
      expect(pair.refreshExpires, 604800);
      expect(client.hasAccessToken, isTrue);
    });

    test('POST /token/refresh uses refresh token and keeps no secret echo',
        () async {
      final captured = <http.Request>[];
      final client = GoCardlessClient(
        client: MockClient((http.Request request) async {
          captured.add(request);
          if (request.url.path == '/api/v2/token/new/') {
            return _json(200, _tokenPayload());
          }
          return _json(200, <String, dynamic>{
            'access': 'access-token-refreshed',
            'access_expires': 3600,
          });
        }),
      );
      await client.obtainTokenPair(secretId: _secretId, secretKey: _secretKey);
      final access = await client.refreshAccessToken();

      expect(captured.length, 2);
      expect(captured[1].url.path, '/api/v2/token/refresh/');
      expect(captured[1].headers.containsKey('authorization'), isFalse);
      expect(
        jsonDecode(captured[1].body) as Map<String, dynamic>,
        <String, dynamic>{'refresh': 'refresh-token-abc'},
      );
      expect(access.accessToken, 'access-token-refreshed');
      expect(access.accessExpires, 3600);
    });

    test('GET /institutions sends country query and Bearer token', () async {
      late http.Request captured;
      final client = GoCardlessClient(
        client: MockClient((http.Request request) async {
          if (request.url.path == '/api/v2/token/new/') {
            return _json(200, _tokenPayload());
          }
          captured = request;
          return _json(200, <dynamic>[
            <String, dynamic>{
              'id': 'SANDBOXFINANCE_SFIN0000',
              'name': 'Sandbox Finance',
            },
          ]);
        }),
      );
      await client.obtainTokenPair(secretId: _secretId, secretKey: _secretKey);
      final institutions = await client.listInstitutions(country: 'FR');

      expect(captured.method, 'GET');
      expect(captured.url.path, '/api/v2/institutions/');
      expect(captured.url.queryParameters['country'], 'FR');
      expect(captured.headers['authorization'], 'Bearer access-token-789');
      expect(institutions.single['id'], 'SANDBOXFINANCE_SFIN0000');
    });

    test('agreement, requisition create/fetch/delete use documented bodies',
        () async {
      final captured = <http.Request>[];
      final client = GoCardlessClient(
        client: MockClient((http.Request request) async {
          captured.add(request);
          switch (request.url.path) {
            case '/api/v2/token/new/':
              return _json(200, _tokenPayload());
            case '/api/v2/agreements/enduser/':
              return _json(200, <String, dynamic>{
                'id': 'agreement-1',
                'access_valid_for_days': 90,
              });
            case '/api/v2/requisitions/':
              return _json(201, <String, dynamic>{
                'id': 'requisition-1',
                'link': 'https://bank.example/consent/requisition-1',
                'status': 'CR',
                'accounts': <dynamic>[],
              });
            case '/api/v2/requisitions/requisition-1/':
              if (request.method == 'DELETE') {
                return http.Response('', 204);
              }
              return _json(200, <String, dynamic>{
                'id': 'requisition-1',
                'status': 'LN',
                'accounts': <dynamic>['account-1'],
              });
            default:
              return _json(404, <String, dynamic>{'summary': 'unexpected path'});
          }
        }),
      );
      await client.obtainTokenPair(secretId: _secretId, secretKey: _secretKey);

      final agreement = await client.createEndUserAgreement(
        institutionId: 'SANDBOXFINANCE_SFIN0000',
      );
      final requisition = await client.createRequisition(
        redirect: 'https://app.example/callback',
        institutionId: 'SANDBOXFINANCE_SFIN0000',
        reference: 'kalix-1',
        agreement: agreement['id'] as String,
      );
      final fetched = await client.getRequisition('requisition-1');
      await client.deleteRequisition('requisition-1');

      final agreementBody =
          jsonDecode(captured[1].body) as Map<String, dynamic>;
      expect(agreementBody, <String, dynamic>{
        'institution_id': 'SANDBOXFINANCE_SFIN0000',
        'max_historical_days': 730,
        'access_valid_for_days': 90,
        'access_scope': <dynamic>['balances', 'details', 'transactions'],
      });
      final requisitionBody =
          jsonDecode(captured[2].body) as Map<String, dynamic>;
      expect(requisitionBody, <String, dynamic>{
        'redirect': 'https://app.example/callback',
        'institution_id': 'SANDBOXFINANCE_SFIN0000',
        'reference': 'kalix-1',
        'agreement': 'agreement-1',
        'user_language': 'FR',
      });
      expect(captured[3].url.path, '/api/v2/requisitions/requisition-1/');
      expect(captured[4].method, 'DELETE');
      expect(requisition['link'], contains('bank.example'));
      expect(fetched['status'], 'LN');
      expect(fetched['accounts'], <dynamic>['account-1']);
    });

    test('account endpoints parse details, balances and transactions', () async {
      final captured = <http.Request>[];
      final client = GoCardlessClient(
        client: MockClient((http.Request request) async {
          captured.add(request);
          switch (request.url.path) {
            case '/api/v2/token/new/':
              return _json(200, _tokenPayload());
            case '/api/v2/accounts/account-1/details/':
              return _json(200, <String, dynamic>{
                'account': <String, dynamic>{
                  'iban': 'FR7630006000011234567890189',
                  'currency': 'EUR',
                },
              });
            case '/api/v2/accounts/account-1/balances/':
              return _json(200, <String, dynamic>{
                'balances': <dynamic>[
                  <String, dynamic>{
                    'balanceAmount': <String, dynamic>{
                      'amount': '123.45',
                      'currency': 'EUR',
                    },
                    'balanceType': 'closingBooked',
                  },
                ],
              });
            case '/api/v2/accounts/account-1/transactions/':
              return _json(200, <String, dynamic>{
                'transactions': <String, dynamic>{
                  'booked': <dynamic>[
                    <String, dynamic>{
                      'transactionId': 'tx-1',
                      'transactionAmount': <String, dynamic>{
                        'amount': '12.34',
                        'currency': 'EUR',
                      },
                      'bookingDate': '2026-01-15',
                      'remittanceInformationUnstructured': 'Cafe',
                    },
                  ],
                  'pending': <dynamic>[
                    <String, dynamic>{
                      'internalTransactionId': 'internal-2',
                      'transactionAmount': <String, dynamic>{
                        'amount': '-5.00',
                        'currency': 'EUR',
                      },
                      'bookingDate': '2026-01-16',
                      'creditorName': 'Shop',
                    },
                  ],
                },
                'last_updated': '2026-01-17T10:00:00Z',
              });
            default:
              return _json(404, <String, dynamic>{'summary': 'unexpected path'});
          }
        }),
      );
      await client.obtainTokenPair(secretId: _secretId, secretKey: _secretKey);

      final details = await client.getAccountDetails('account-1');
      final balances = await client.getAccountBalances('account-1');
      final transactions = await client.getAccountTransactions(
        'account-1',
        dateFrom: '2026-01-01',
        dateTo: '2026-01-31',
      );

      expect(
        (details['account'] as Map<String, dynamic>)['iban'],
        'FR7630006000011234567890189',
      );
      expect((balances['balances'] as List<dynamic>).length, 1);
      expect(
        (transactions['transactions'] as Map<String, dynamic>)['booked'],
        hasLength(1),
      );
      expect(captured[3].url.queryParameters['date_from'], '2026-01-01');
      expect(captured[3].url.queryParameters['date_to'], '2026-01-31');
      expect(normalizeAccountDetails(details)['iban'],
          'FR7630006000011234567890189');
      expect(normalizeBalances(balances)['amount'], 12345);
    });

    test('booked + pending duplicates are detected after normalization',
        () async {
      final bookedTransaction = <String, dynamic>{
        'transactionId': 'tx-1',
        'transactionAmount': <String, dynamic>{
          'amount': '12.34',
          'currency': 'EUR',
        },
        'bookingDate': '2026-01-15',
        'remittanceInformationUnstructured': 'Cafe',
      };
      final client = GoCardlessClient(
        client: MockClient((http.Request request) async {
          if (request.url.path == '/api/v2/token/new/') {
            return _json(200, _tokenPayload());
          }
          return _json(200, <String, dynamic>{
            'transactions': <String, dynamic>{
              'booked': <dynamic>[bookedTransaction],
              'pending': <dynamic>[
                bookedTransaction,
                <String, dynamic>{
                  'transactionId': 'tx-2',
                  'transactionAmount': <String, dynamic>{
                    'amount': '-5.00',
                    'currency': 'EUR',
                  },
                  'bookingDate': '2026-01-16',
                  'remittanceInformationUnstructured': 'Shop',
                },
              ],
            },
          });
        }),
      );
      await client.obtainTokenPair(secretId: _secretId, secretKey: _secretKey);
      final response = await client.getAccountTransactions('account-1');
      final report = normalizeTransactionsWithMeta(response);
      final transactions = report['transactions'] as List<Map<String, dynamic>>;

      expect(transactions, hasLength(2));
      expect(report['bookedCount'], 1);
      expect(report['pendingCount'], 2);
      expect(report['duplicateCount'], 1);
      expect(transactions.first['bookingStatus'], 'booked');
      expect(transactions.last['bookingStatus'], 'pending');
    });

    test('400/401/429/503 map to typed errors with scrubbed details', () async {
      for (final status in <int>[400, 401, 429, 503]) {
        final client = GoCardlessClient(
          client: MockClient((http.Request request) async {
            if (request.url.path == '/api/v2/token/new/') {
              return _json(200, _tokenPayload());
            }
            return _json(status, <String, dynamic>{
              'summary': 'Upstream error',
              'detail': 'Rejected credentials $_secretKey',
              'status_code': '$status',
              'type': 'api_error',
            });
          }),
        );
        await client.obtainTokenPair(
          secretId: _secretId,
          secretKey: _secretKey,
        );

        try {
          await client.listInstitutions(country: 'FR');
          fail('Expected GoCardlessApiException for $status');
        } on GoCardlessApiException catch (error) {
          expect(error.statusCode, status);
          expect(error.summary, 'Upstream error');
          expect(error.detail, contains('[REDACTED]'));
          expect(error.type, 'api_error');
          final message = error.toString();
          expect(message, contains('statusCode: $status'));
          expect(message, isNot(contains(_secretId)));
          expect(message, isNot(contains(_secretKey)));
          expect(message, isNot(contains('access-token-789')));
          expect(message, isNot(contains('refresh-token-abc')));
        }
      }
    });

    test('error without a JSON body uses a status-based summary', () async {
      final client = GoCardlessClient(
        client: MockClient((http.Request request) async {
          if (request.url.path == '/api/v2/token/new/') {
            return _json(200, _tokenPayload());
          }
          return http.Response('', 429);
        }),
      );
      await client.obtainTokenPair(secretId: _secretId, secretKey: _secretKey);

      expect(
        () => client.listInstitutions(),
        throwsA(
          isA<GoCardlessApiException>()
              .having((e) => e.statusCode, 'statusCode', 429)
              .having((e) => e.summary, 'summary', 'Too many requests'),
        ),
      );
    });

    test('missing fields and empty responses throw typed exceptions', () async {
      Future<GoCardlessApiException> capture(
        Future<void> Function(GoCardlessClient client) action,
        http.Response Function(http.Request request) respond,
      ) async {
        final client = GoCardlessClient(client: MockClient((request) async {
          return respond(request);
        }));
        try {
          await action(client);
        } on GoCardlessApiException catch (error) {
          return error;
        }
        fail('Expected GoCardlessApiException');
      }

      final missingAccess = await capture(
        (client) async {
          await client.obtainTokenPair(
            secretId: _secretId,
            secretKey: _secretKey,
          );
        },
        (_) => _json(200, <String, dynamic>{
          'refresh': 'r',
          'access_expires': 1,
          'refresh_expires': 1,
        }),
      );
      expect(missingAccess.summary, 'Invalid response');
      expect(missingAccess.detail, contains('access'));

      final emptyBody = await capture(
        (client) async {
          await client.obtainTokenPair(
            secretId: _secretId,
            secretKey: _secretKey,
          );
        },
        (_) => http.Response('', 200),
      );
      expect(emptyBody.summary, 'Invalid response');
      expect(emptyBody.detail, contains('empty'));

      final notAList = await capture(
        (client) async {
          await client.obtainTokenPair(
            secretId: _secretId,
            secretKey: _secretKey,
          );
          await client.listInstitutions();
        },
        (request) => request.url.path == '/api/v2/token/new/'
            ? _json(200, _tokenPayload())
            : _json(200, <String, dynamic>{}),
      );
      expect(notAList.detail, contains('not a JSON list'));

      final missingTransactions = await capture(
        (client) async {
          await client.obtainTokenPair(
            secretId: _secretId,
            secretKey: _secretKey,
          );
          await client.getAccountTransactions('account-1');
        },
        (request) => request.url.path == '/api/v2/token/new/'
            ? _json(200, _tokenPayload())
            : _json(200, <String, dynamic>{}),
      );
      expect(missingTransactions.detail, contains('transactions'));
    });
  });
}
