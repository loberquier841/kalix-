import 'package:kalix_gocardless_connector/normalizer.dart';
import 'package:test/test.dart';

Map<String, dynamic> _amount(String value) => <String, dynamic>{
      'transactionAmount': <String, dynamic>{
        'amount': value,
        'currency': 'EUR',
      },
    };

Map<String, dynamic> _booked(String id, String amount, String label) =>
    <String, dynamic>{
      ..._amount(amount),
      'transactionId': id,
      'bookingDate': '2026-01-15',
      'valueDate': '2026-01-16',
      'remittanceInformationUnstructured': label,
    };

void main() {
  group('parseAmountToCents', () {
    test('parses decimal strings exactly, without floating point', () {
      expect(parseAmountToCents('12.34'), 1234);
      expect(parseAmountToCents('0.05'), 5);
      expect(parseAmountToCents('-0.05'), -5);
      expect(parseAmountToCents('+1.5'), 150);
      expect(parseAmountToCents('7'), 700);
      expect(parseAmountToCents('0'), 0);
      expect(parseAmountToCents('1 234,56'), 123456);
      expect(parseAmountToCents(42), 4200);
      // A value that binary floating point cannot represent exactly.
      expect(parseAmountToCents('0.29') + parseAmountToCents('0.01'), 30);
    });

    test('rejects malformed or overly precise amounts', () {
      expect(() => parseAmountToCents('abc'), throwsFormatException);
      expect(() => parseAmountToCents('1.234'), throwsFormatException);
      expect(() => parseAmountToCents(null), throwsFormatException);
    });
  });

  group('transaction labels and fingerprints', () {
    test('uses documented label precedence', () {
      expect(
        chooseTransactionLabel(<String, dynamic>{
          'remittanceInformationUnstructured': 'first',
          'remittanceInformationUnstructuredArray': <dynamic>['second'],
          'additionalInformation': 'third',
          'creditorName': 'fourth',
          'debtorName': 'fifth',
          'transactionId': 'sixth',
        }),
        'first',
      );
      expect(
        chooseTransactionLabel(<String, dynamic>{
          'remittanceInformationUnstructuredArray': <dynamic>['', 'second'],
          'additionalInformation': 'third',
        }),
        'second',
      );
      expect(
        chooseTransactionLabel(<String, dynamic>{
          'creditorName': 'Shop',
          'debtorName': 'Me',
        }),
        'Shop',
      );
      expect(chooseTransactionLabel(<String, dynamic>{}), '');
    });

    test('fingerprint is deterministic and sensitive to date/amount/label',
        () {
      final first = transactionFingerprint(
        date: '2026-01-15T00:00:00.000',
        amount: 1234,
        label: 'Cafe',
      );
      expect(first, matches(RegExp(r'^[0-9a-f]{8}$')));
      expect(
        first,
        transactionFingerprint(
          date: '2026-01-15T00:00:00.000',
          amount: 1234,
          label: 'Cafe',
        ),
      );
      expect(
        first,
        isNot(transactionFingerprint(
          date: '2026-01-15T00:00:00.000',
          amount: 1235,
          label: 'Cafe',
        )),
      );
      expect(
        first,
        isNot(transactionFingerprint(
          date: '2026-01-15T00:00:00.000',
          amount: 1234,
          label: 'Shop',
        )),
      );
    });

    test('normalizes dates with DateTime.tryParse and exposes cents', () {
      final normalized = normalizeTransaction(
        _booked('tx-1', '12.34', 'Cafe'),
        bookingStatus: 'booked',
      );
      expect(normalized['amount'], 1234);
      expect(normalized['currency'], 'EUR');
      expect(normalized['label'], 'Cafe');
      expect(normalized['bookingDate'], DateTime.parse('2026-01-15').toIso8601String());
      expect(normalized['valueDate'], DateTime.parse('2026-01-16').toIso8601String());
      expect(normalized['bookingStatus'], 'booked');
    });
  });

  group('booked/pending merge and dedupe', () {
    test('merges both lists and keeps first (booked) occurrence', () {
      final response = <String, dynamic>{
        'transactions': <String, dynamic>{
          'booked': <dynamic>[
            _booked('tx-1', '12.34', 'Cafe'),
          ],
          'pending': <dynamic>[
            _booked('tx-1', '12.34', 'Cafe'),
            _booked('tx-2', '-5.00', 'Shop'),
          ],
        },
        'last_updated': '2026-01-17T10:00:00Z',
      };

      final report = normalizeTransactionsWithMeta(response);
      final transactions = report['transactions'] as List<Map<String, dynamic>>;

      expect(transactions, hasLength(2));
      expect(report['bookedCount'], 1);
      expect(report['pendingCount'], 2);
      expect(report['duplicateCount'], 1);
      expect(report['lastUpdated'], DateTime.parse('2026-01-17T10:00:00Z').toIso8601String());
      expect(transactions.map((e) => e['bookingStatus']).toList(),
          <dynamic>['booked', 'pending']);
      expect(transactions.first['amount'], 1234);
      expect(transactions.last['amount'], -500);
      expect(normalizeTransactions(response), hasLength(2));
    });

    test('dedupes by internalTransactionId and fingerprint', () {
      final byInternal = normalizeTransactionsWithMeta(<String, dynamic>{
        'transactions': <String, dynamic>{
          'booked': <dynamic>[
            <String, dynamic>{
              ..._amount('10.00'),
              'internalTransactionId': 'internal-1',
              'bookingDate': '2026-02-01',
              'remittanceInformationUnstructured': 'A',
            },
          ],
          'pending': <dynamic>[
            <String, dynamic>{
              ..._amount('10.00'),
              'internalTransactionId': 'internal-1',
              'bookingDate': '2026-02-02',
              'remittanceInformationUnstructured': 'B',
            },
          ],
        },
      });
      expect(byInternal['duplicateCount'], 1);

      final byFingerprint = normalizeTransactionsWithMeta(<String, dynamic>{
        'transactions': <String, dynamic>{
          'booked': <dynamic>[
            <String, dynamic>{
              ..._amount('10.00'),
              'bookingDate': '2026-02-01',
              'remittanceInformationUnstructured': 'A',
            },
          ],
          'pending': <dynamic>[
            <String, dynamic>{
              ..._amount('10.00'),
              'bookingDate': '2026-02-01',
              'remittanceInformationUnstructured': 'A',
            },
          ],
        },
      });
      expect(byFingerprint['duplicateCount'], 1);
      expect(byFingerprint['transactions'], hasLength(1));
    });
  });

  group('balances and details', () {
    test('picks closingBooked first and exposes every balance', () {
      final normalized = normalizeBalances(<String, dynamic>{
        'balances': <dynamic>[
          <String, dynamic>{
            'balanceAmount': <String, dynamic>{
              'amount': '50.00',
              'currency': 'EUR',
            },
            'balanceType': 'closingAvailable',
          },
          <String, dynamic>{
            'balanceAmount': <String, dynamic>{
              'amount': '60.00',
              'currency': 'EUR',
            },
            'balanceType': 'expected',
          },
          <String, dynamic>{
            'balanceAmount': <String, dynamic>{
              'amount': '70.00',
              'currency': 'EUR',
            },
            'balanceType': 'interimBooked',
          },
          <String, dynamic>{
            'balanceAmount': <String, dynamic>{
              'amount': '80.00',
              'currency': 'EUR',
            },
            'balanceType': 'closingBooked',
          },
        ],
      });

      expect(normalized['amount'], 8000);
      expect(normalized['balanceType'], 'closingBooked');
      expect(normalized['currency'], 'EUR');
      expect(normalized['balances'], hasLength(4));
      expect((normalized['byType'] as Map<String, dynamic>).keys,
          containsAll(<dynamic>['expected', 'closingAvailable', 'interimBooked', 'closingBooked']));
    });

    test('falls back to the first available balance type', () {
      final normalized = normalizeBalances(<String, dynamic>{
        'balances': <dynamic>[
          <String, dynamic>{
            'balanceAmount': <String, dynamic>{
              'amount': '9.99',
              'currency': 'EUR',
            },
            'balanceType': 'forwardAvailable',
          },
        ],
      });
      expect(normalized['amount'], 999);
      expect(normalized['balanceType'], 'forwardAvailable');
    });

    test('normalizes documented account detail fields', () {
      final normalized = normalizeAccountDetails(<String, dynamic>{
        'account': <String, dynamic>{
          'resourceId': 'account-1',
          'currency': 'EUR',
          'iban': 'FR7630006000011234567890189',
          'name': 'Compte courant',
          'displayName': 'Compte',
          'ownerName': 'Ada Lovelace',
          'product': 'Current',
          'status': 'READY',
        },
      });

      expect(normalized['id'], 'account-1');
      expect(normalized['currency'], 'EUR');
      expect(normalized['iban'], 'FR7630006000011234567890189');
      expect(normalized['name'], 'Compte courant');
      expect(normalized['displayName'], 'Compte');
      expect(normalized['ownerName'], 'Ada Lovelace');
      expect(normalized['product'], 'Current');
      expect(normalized['status'], 'READY');
    });
  });
}
