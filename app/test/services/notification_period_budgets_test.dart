import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/period_budget.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/notification_service.dart';

void main() {
  final now = DateTime(2026, 12, 16);
  Transaction spend(int cents, DateTime date) => Transaction(
        id: '$cents$date',
        amountCents: cents,
        category: 'Loisirs',
        description: 'x',
        date: date,
        type: TransactionType.expense,
      );
  List<BudgetNotification> check(BudgetPeriod period, List<Transaction> txs,
          [DateTime? at]) =>
      NotificationRules.checkPeriodBudgets(
        budgets: [
          PeriodBudget(id: 'p', category: 'Loisirs', period: period, amountCents: 10000)
        ],
        transactions: txs,
        now: at ?? now,
      );

  test('rien sous 90 %', () {
    expect(check(BudgetPeriod.weekly, [spend(8900, now)]), isEmpty);
  });

  test('avertit à 90 %, critique à 100 %', () {
    expect(check(BudgetPeriod.weekly, [spend(9000, now)]).single.severity,
        NotificationSeverity.warning);
    expect(check(BudgetPeriod.weekly, [spend(10000, now)]).single.severity,
        NotificationSeverity.critical);
  });

  test('une alerte par semaine', () {
    final next = now.add(const Duration(days: 7));
    expect(
      check(BudgetPeriod.weekly, [spend(12000, now)]).single.id,
      isNot(check(BudgetPeriod.weekly, [spend(12000, next)], next).single.id),
    );
  });

  test('le plafond annuel compte toute l’année', () {
    expect(
      check(BudgetPeriod.yearly,
          [spend(6000, DateTime(2026, 2, 1)), spend(5000, now)]),
      hasLength(1),
    );
  });
}
