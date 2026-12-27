import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/banking/bank_label.dart';

void main() {
  test('variantes du même commerçant', () {
    for (final l in [
      'CARREFOUR MARKET PARIS 18',
      'CB CARREFOUR CITY 12/03',
      'Carrefour.fr',
    ]) {
      expect(merchantName(l), 'Carrefour', reason: l);
    }
    expect(merchantName('BEDFORD HOTEL'), isNull);
    expect(merchantName('VIREMENT LOYER'), isNull);
  });

  test('frais et intérêts bancaires', () {
    expect(suggestBankCategory('AGIOS DU TRIMESTRE', -450), bankFeesCategory);
    expect(suggestBankCategory('COTISATION CARTE VISA', -250), bankFeesCategory);
    expect(suggestBankCategory('Frais de tenue de compte', -200), bankFeesCategory);
    expect(suggestBankCategory('INTÉRÊTS LIVRET A', 1200), interestCategory);
    expect(suggestBankCategory('COTISATION CLUB SPORT', -3000), isNull);
  });
}
