import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/financial_score.dart';

void main() {
  Transaction tx(int cents, TransactionType type, {String category = 'Courses'}) =>
      Transaction(
          id: '$cents$type$category',
          amountCents: cents,
          category: category,
          description: 'x',
          date: DateTime(2026, 6, 5),
          type: type);

  FinancialScore? score(
          {int spent = 150000, int debt = 0, double budget = 2000}) =>
      FinancialScore.compute(
        transactions: [
          tx(200000, TransactionType.income),
          tx(spent, TransactionType.expense),
        ],
        debtCents: debt,
        monthlyBudgets: {'Courses': budget},
        now: DateTime(2026, 6, 20),
      );

  test('la note monte avec l’épargne et baisse avec les dettes', () {
    expect(score()!.total, 100);
    expect(score(spent: 195000)!.total, lessThan(score()!.total));
    expect(score(debt: 1200000)!.total, lessThan(score()!.total));
    expect(score(budget: 1000)!.total, lessThan(score()!.total));
  });

  test('pas de revenu, pas de note', () {
    expect(
        FinancialScore.compute(
            transactions: [],
            debtCents: 0,
            monthlyBudgets: {},
            now: DateTime(2026, 6, 20)),
        isNull);
  });

  test('50 € par mois pendant un an font 600 €, plus avec des intérêts', () {
    expect(simulateSavings(5000, 12), 60000);
    expect(simulateSavings(5000, 12, yearlyRate: 0.03), greaterThan(60000));
  });
}
