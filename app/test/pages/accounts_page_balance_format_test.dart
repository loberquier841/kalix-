import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:kalix/pages/accounts_page.dart';

void main() {
  String amount(double value) => NumberFormat('#,##0.00', 'fr_FR').format(value);

  test('150 000 centimes s’affichent 1 500,00 €, pas 150 000 €', () {
    expect(AccountsPage.formatCents(150000, 'EUR'), '${amount(1500)} €');
  });

  test('un solde négatif garde son signe', () {
    expect(AccountsPage.formatCents(-4599, 'EUR'), '-${amount(45.99)} €');
  });

  test('une autre devise garde son code', () {
    expect(AccountsPage.formatCents(1250, 'CHF'), '${amount(12.5)} CHF');
  });
}
