import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/period_budget.dart';
import 'package:kalix/models/transaction.dart';

void main() {
  Transaction tx(int cents,
          {String category = 'Courses',
          String account = 'a',
          List<String> tags = const [],
          DateTime? date}) =>
      Transaction(
        id: '$cents$account',
        amountCents: cents,
        category: category,
        description: 'x',
        date: date ?? DateTime(2026, 3, 10),
        type: TransactionType.expense,
        accountId: account,
        tags: tags,
      );
  int spent(String scope, BudgetPeriod period, List<Transaction> list) =>
      PeriodBudget(id: 'b', category: scope, period: period, amountCents: 1)
          .spentCents(list, DateTime(2026, 3, 11));

  final list = [
    tx(100),
    tx(200, account: 'b', category: 'Autre'),
    tx(400, category: 'Travaux', tags: ['Cuisine']),
    tx(800, date: DateTime(2026, 5, 1)),
  ];

  test('budget par compte et par projet', () {
    expect(spent('@compte:b:Livret', BudgetPeriod.yearly, list), 200);
    expect(spent('@projet:cuisine', BudgetPeriod.yearly, list), 400);
    expect(spent('Courses', BudgetPeriod.yearly, list), 900);
  });

  test('période choisie de 45 jours', () {
    expect(spent('@du:2026-03-01:45|Courses', BudgetPeriod.custom, list), 100);
    expect(spent('@du:2026-03-01:62|Courses', BudgetPeriod.custom, list), 900);
    const b = PeriodBudget(
        id: 'b',
        category: '@du:2026-03-01:45|@compte:a:Courant',
        period: BudgetPeriod.custom,
        amountCents: 1);
    expect(b.title, 'Compte Courant');
  });
}
