import 'package:kalix_bank_connector/bridge_normalizer.dart';
import 'package:test/test.dart';

void main() {
  group('Bridge normalizer', () {
    test('normalizeBridgeAccountDetails maps documented account fields', () {
      final result = normalizeBridgeAccountDetails(<String, dynamic>{
        'id': 48178048,
        'name': 'Compte Courant 1',
        'iban': 'FR6914508000303386763591H62',
        'currency_code': 'EUR',
        'type': 'checking',
        'data_access': 'enabled',
        'last_refresh_status': null,
      });

      expect(result['id'], '48178048');
      expect(result['iban'], 'FR6914508000303386763591H62');
      expect(result['name'], 'Compte Courant 1');
      expect(result['currency'], 'EUR');
      expect(result['product'], 'checking');
      expect(result['status'], isNull);
      expect(result['raw'], isA<Map<String, dynamic>>());
    });

    test('normalizeBridgeAccountDetails marks a disabled account', () {
      final result = normalizeBridgeAccountDetails(<String, dynamic>{
        'id': 1,
        'data_access': 'disabled',
      });
      expect(result['status'], 'disabled');
    });

    test('normalizeBridgeBalances builds interimBooked (balance) and interimAvailable (instant_balance)',
        () {
      final result = normalizeBridgeBalances(<String, dynamic>{
        'id': 1,
        'balance': 1489.54,
        'instant_balance': 1500.00,
        'currency_code': 'EUR',
      });

      expect(result['amount'], 148954);
      expect(result['balanceType'], 'interimBooked');
      expect(result['currency'], 'EUR');
      final balances = result['balances'] as List;
      expect(balances, hasLength(2));
      final byType = result['byType'] as Map;
      expect((byType['interimAvailable'] as Map)['amount'], 150000);
    });

    test('normalizeBridgeTransaction maps a booked (non-future) transaction', () {
      final result = normalizeBridgeTransaction(<String, dynamic>{
        'id': 33000191035700,
        'clean_description': 'CB Mad Cours Marjane M.m G',
        'provider_description': 'PAIEMENT PAR CARTE 09/11/2024',
        'amount': -6.92,
        'currency_code': 'EUR',
        'date': '2024-11-09',
        'booking_date': '2024-11-09',
        'deleted': false,
        'future': false,
      });

      expect(result['id'], '33000191035700');
      expect(result['amount'], -692);
      expect(result['label'], 'CB Mad Cours Marjane M.m G');
      expect(result['bookingStatus'], 'booked');
      expect(result['currency'], 'EUR');
    });

    test('normalizeBridgeTransaction marks a future-dated transaction as pending', () {
      final result = normalizeBridgeTransaction(<String, dynamic>{
        'id': 1,
        'clean_description': 'Prélèvement à venir',
        'amount': -10.0,
        'date': '2099-01-01',
        'future': true,
      });
      expect(result['bookingStatus'], 'pending');
    });

    test('normalizeBridgeTransactionsWithMeta drops deleted transactions and dedupes by id', () {
      final result = normalizeBridgeTransactionsWithMeta(<Map<String, dynamic>>[
        <String, dynamic>{
          'id': 1,
          'clean_description': 'A',
          'amount': -1.0,
          'date': '2026-01-01',
          'deleted': false,
        },
        <String, dynamic>{
          'id': 1,
          'clean_description': 'A (dup)',
          'amount': -1.0,
          'date': '2026-01-01',
          'deleted': false,
        },
        <String, dynamic>{
          'id': 2,
          'clean_description': 'Retiré par la banque',
          'amount': -5.0,
          'date': '2026-01-02',
          'deleted': true,
        },
      ]);

      final transactions = result['transactions'] as List;
      expect(transactions, hasLength(1));
      expect(result['duplicateCount'], 1);
      expect(result['bookedCount'], 1);
    });
  });
}
