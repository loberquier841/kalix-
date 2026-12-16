import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/category.dart';
import 'package:kalix/models/transaction.dart';

void main() {
  const rules = CategoryValidationRules(maxAmountCents: 5000);

  test('une catégorie plafonnée accepte un remboursement sous le plafond', () {
    expect(
      rules.validateTransaction(
          amountCents: 2000, type: TransactionType.refund, notes: null),
      isNull,
    );
  });

  test('le plafond s’applique toujours au remboursement', () {
    expect(
      rules.validateTransaction(
          amountCents: 9000, type: TransactionType.refund, notes: null),
      contains('Montant maximum'),
    );
  });

  test('un type réellement exclu reste refusé', () {
    const expenseOnly =
        CategoryValidationRules(allowedTypes: [TransactionType.expense]);
    expect(
      expenseOnly.validateTransaction(
          amountCents: 2000, type: TransactionType.income, notes: null),
      contains('non autorisé'),
    );
  });
}
