import 'package:kalix_bank_connector/powens_normalizer.dart';
import 'package:test/test.dart';

void main() {
  group('Powens normalizer', () {
    test('normalizePowensAccountDetails maps documented account fields', () {
      final result = normalizePowensAccountDetails(<String, dynamic>{
        'id': 100,
        'iban': 'FR7612345',
        'name': 'Compte courant',
        'original_name': 'CPTE COURANT',
        'company_name': null,
        'currency': <String, dynamic>{'id': 'EUR'},
        'type': <String, dynamic>{'id': 'checking', 'name': 'Compte courant'},
        'disabled': false,
        'error': null,
      });

      expect(result['id'], '100');
      expect(result['iban'], 'FR7612345');
      expect(result['name'], 'Compte courant');
      expect(result['currency'], 'EUR');
      expect(result['product'], 'Compte courant');
      expect(result['status'], isNull);
      expect(result['raw'], isA<Map<String, dynamic>>());
    });

    test('normalizePowensAccountDetails marks a disabled account', () {
      final result = normalizePowensAccountDetails(<String, dynamic>{
        'id': 101,
        'disabled': true,
      });
      expect(result['status'], 'disabled');
    });

    test('normalizePowensBalances builds current (balance) and expected (coming)', () {
      final result = normalizePowensBalances(<String, dynamic>{
        'id': 100,
        'balance': '1234.56',
        'coming': '-45.00',
        'currency': <String, dynamic>{'id': 'EUR'},
      });

      expect(result['currency'], 'EUR');
      expect(result['amount'], 123456);
      expect(result['balanceType'], 'interimBooked');
      final balances = result['balances'] as List;
      expect(balances, hasLength(2));
      final byType = result['byType'] as Map<String, dynamic>;
      expect((byType['expected'] as Map<String, dynamic>)['amount'], -4500);
    });

    test('normalizePowensBalances falls back when balance is missing', () {
      final result = normalizePowensBalances(<String, dynamic>{
        'id': 100,
        'coming': '10.00',
        'currency': <String, dynamic>{'id': 'EUR'},
      });
      expect(result['balanceType'], 'expected');
      expect(result['amount'], 1000);
    });

    test('normalizePowensTransaction prefers wording, parses value and coming flag', () {
      final result = normalizePowensTransaction(
        <String, dynamic>{
          'id': 7,
          'value': '-45.30',
          'date': '2026-12-10',
          'vdate': '2026-12-11',
          'wording': 'Courses Super U',
          'original_wording': 'CB SUPER U 1210',
          'coming': true,
        },
        currency: 'EUR',
      );

      expect(result['id'], '7');
      expect(result['transactionId'], '7');
      expect(result['amount'], -4530);
      expect(result['currency'], 'EUR');
      expect(result['label'], 'Courses Super U');
      expect(result['bookingStatus'], 'pending');
      expect(result['bookingDate'], isNotNull);
    });

    test('normalizePowensTransaction falls back to original_wording when wording is empty',
        () {
      final result = normalizePowensTransaction(<String, dynamic>{
        'id': 8,
        'value': '12.00',
        'original_wording': 'VIR SALAIRE',
        'coming': false,
      });
      expect(result['label'], 'VIR SALAIRE');
      expect(result['bookingStatus'], 'booked');
    });

    test('normalizePowensTransactionsWithMeta dedupes by id and counts booked/pending', () {
      final result = normalizePowensTransactionsWithMeta(
        <Map<String, dynamic>>[
          <String, dynamic>{'id': 1, 'value': '-10.00', 'wording': 'A', 'coming': false},
          <String, dynamic>{'id': 1, 'value': '-10.00', 'wording': 'A', 'coming': false},
          <String, dynamic>{'id': 2, 'value': '5.00', 'wording': 'B', 'coming': true},
        ],
        currency: 'EUR',
      );

      final transactions = result['transactions'] as List;
      expect(transactions, hasLength(2));
      expect(result['duplicateCount'], 1);
      expect(result['bookedCount'], 1);
      expect(result['pendingCount'], 1);
    });
  });
}
