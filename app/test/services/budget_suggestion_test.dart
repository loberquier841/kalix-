import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/budget_service.dart';

void main() {
  Transaction tx(double amount, DateTime date,
          {String category = 'Courses',
          TransactionType type = TransactionType.expense}) =>
      Transaction(
        id: '$amount-$date-$category-$type',
        amount: amount,
        category: category,
        description: '',
        date: date,
        type: type,
      );
  final now = DateTime(2026, 4, 15);
  double? suggest(List<Transaction> txs) =>
      BudgetService.suggestMonthlyBudget(txs, 'Courses', now);

  test('moyenne des trois mois précédents, arrondie à la dizaine supérieure', () {
    expect(
      suggest([
        tx(300, DateTime(2026, 1, 5)),
        tx(320, DateTime(2026, 2, 5)),
        tx(341, DateTime(2026, 3, 5)),
      ]),
      330,
    );
  });

  test('le mois en cours et les mois plus anciens ne comptent pas', () {
    expect(
      suggest([
        tx(200, DateTime(2026, 3, 5)),
        tx(9999, DateTime(2026, 4, 5)),
        tx(9999, DateTime(2025, 12, 31)),
      ]),
      200,
    );
  });

  test('revenus, remboursements et autres catégories sont ignorés', () {
    expect(
      suggest([
        tx(500, DateTime(2026, 3, 5), type: TransactionType.income),
        tx(500, DateTime(2026, 3, 5), type: TransactionType.refund),
        tx(500, DateTime(2026, 3, 5), category: 'Loisirs'),
      ]),
      isNull,
    );
  });

  test('un passage d’année est géré', () {
    expect(
      BudgetService.suggestMonthlyBudget(
          [tx(150, DateTime(2025, 12, 5))], 'Courses', DateTime(2026, 1, 10)),
      150,
    );
  });
}
