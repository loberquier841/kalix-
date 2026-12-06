import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/currency_service.dart';

void main() {
  group('CurrencyService', () {
    final service = CurrencyService.instance;

    test('conversion identique renvoie le montant exact', () {
      final res = service.convertCents(
        amountCents: 10000,
        fromCurrency: 'EUR',
        toCurrency: 'EUR',
      );
      expect(res, 10000);
    });

    test('conversion EUR vers USD applique le taux', () {
      final res = service.convertCents(
        amountCents: 10000, // 100.00 EUR
        fromCurrency: 'EUR',
        toCurrency: 'USD',
      );
      expect(res, 10800); // 108.00 USD
    });

    test('devise inconnue renvoie null au lieu de fausser les calculs', () {
      final res = service.convertCents(
        amountCents: 5000,
        fromCurrency: 'XYZ',
        toCurrency: 'EUR',
      );
      expect(res, isNull);
    });

    test('aggrégation par devise isole chaque devise', () {
      final items = [
        (currency: 'EUR', amountCents: 5000),
        (currency: 'USD', amountCents: 3000),
        (currency: 'EUR', amountCents: 2000),
      ];
      final grouped = service.aggregateByCurrency(items);
      expect(grouped['EUR'], 7000);
      expect(grouped['USD'], 3000);
    });
  });
}
