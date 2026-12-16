import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/period_budget.dart';
import 'package:kalix/models/transaction.dart';

void main() {
  Transaction tx(int cents, DateTime date,
          {String category = 'Courses',
          TransactionType type = TransactionType.expense,
          bool deleted = false}) =>
      Transaction(
        id: '$date$cents',
        amountCents: cents,
        category: category,
        description: '',
        date: date,
        type: type,
        isDeleted: deleted,
      );

  PeriodBudget budget(BudgetPeriod period) =>
      PeriodBudget(id: 'b', category: 'Courses', period: period, amountCents: 8000);

  // Mercredi 16 décembre 2026 : la semaine va du lundi 14 au dimanche 20.
  final now = DateTime(2026, 12, 16, 15);

  test('la semaine va du lundi 0 h au dimanche 23 h 59', () {
    final txs = [
      tx(1, DateTime(2026, 12, 13, 23, 59)),
      tx(20, DateTime(2026, 12, 14)),
      tx(300, DateTime(2026, 12, 20, 23, 59)),
      tx(4000, DateTime(2026, 12, 21)),
    ];
    expect(budget(BudgetPeriod.weekly).spentCents(txs, now), 320);
  });

  test('une semaine à cheval sur deux années reste une seule semaine', () {
    final txs = [tx(5, DateTime(2026, 12, 28)), tx(60, DateTime(2027, 1, 3))];
    expect(budget(BudgetPeriod.weekly).spentCents(txs, DateTime(2027, 1, 1)), 65);
  });

  test('l’année civile en cours seulement', () {
    final txs = [
      tx(1, DateTime(2025, 12, 31)),
      tx(20, DateTime(2026, 1, 1)),
      tx(300, DateTime(2026, 12, 31, 23)),
      tx(4000, DateTime(2027, 1, 1)),
    ];
    expect(budget(BudgetPeriod.yearly).spentCents(txs, now), 320);
  });

  test('seules les dépenses non supprimées de la catégorie comptent', () {
    final txs = [
      tx(100, now),
      tx(200, now, category: 'Loisirs'),
      tx(400, now, type: TransactionType.income),
      tx(800, now, deleted: true),
    ];
    expect(budget(BudgetPeriod.weekly).spentCents(txs, now), 100);
  });
}
