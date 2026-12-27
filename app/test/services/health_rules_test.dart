import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/recurring_transaction.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/financial_score.dart';
import 'package:kalix/services/health_rules.dart';
import 'package:kalix/services/notification_service.dart';

var _n = 0;
Transaction tx(String label, int cents, DateTime date,
        {TransactionType type = TransactionType.expense,
        String category = 'Loisirs',
        List<String>? tags}) =>
    Transaction(
        id: 't${_n++}',
        amountCents: cents,
        category: category,
        description: label,
        date: date,
        type: type,
        tags: tags);

RecurringTransaction rule(int cents, DateTime next,
        [TransactionType type = TransactionType.expense]) =>
    RecurringTransaction(
        id: 'r${_n++}',
        name: 'r',
        amountCents: cents,
        category: 'x',
        type: type,
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime(2026),
        nextGenerationDate: next,
        userId: 'primary',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026));

void main() {
  final now = DateTime(2026, 12, 10);

  test('découvert prévu avant le salaire, et somme sans risque', () {
    final o = monthOutlook(
        availableCents: 50000,
        rules: [
          rule(80000, DateTime(2026, 12, 15)),
          rule(200000, DateTime(2026, 12, 28), TransactionType.income),
        ],
        monthlySavingsCents: 0,
        now: now);
    expect(o.overdraftOn, DateTime(2026, 12, 15));
    expect(o.endBalanceCents, 170000);
    expect(o.safeCents, 0, reason: 'le salaire pas encore arrivé ne compte pas');
  });

  test('la somme sans risque baisse après une dépense', () {
    int safe(int available, List<RecurringTransaction> rules) => monthOutlook(
            availableCents: available,
            rules: rules,
            monthlySavingsCents: 10000,
            now: now)
        .safeCents;
    final rules = [rule(20000, DateTime(2026, 12, 20))];
    expect(safe(100000, rules), 63000);
    expect(safe(95000, rules), 58500);
    // Le prélèvement prévu ne se produit pas (règle retirée) : ça remonte.
    expect(safe(95000, const []), 76500);
  });

  test('abonnement au même prix depuis six mois : probablement oublié', () {
    final list = [
      for (var m = 6; m <= 12; m++) tx('NETFLIX', 999, DateTime(2026, m, 3)),
      for (var m = 6; m <= 12; m++)
        tx('LOYER', 70000, DateTime(2026, m, 1), category: 'Logement'),
      for (var m = 10; m <= 12; m++) tx('SPOTIFY', 1099, DateTime(2026, m, 4)),
    ];
    final found = forgottenSubscriptions(transactions: list, now: now);
    expect(found.map((s) => s.name), ['NETFLIX']);
    expect(found.single.months, 7);
  });

  test('frais bancaires signalés', () {
    final alerts = NotificationRules.checkBankFees(transactions: [
      tx('COMMISSION D\'INTERVENTION', 800, DateTime(2026, 12, 9)),
      tx('BOULANGERIE', 300, DateTime(2026, 12, 9)),
      tx('AGIOS', 500, DateTime(2026, 11, 1)),
    ], now: now);
    expect(alerts, hasLength(1));
  });

  test('remboursement attendu : reçu, en attente ou absent', () {
    final a = tx('Retour colis', 4000, DateTime(2026, 12, 1),
        tags: [expectedRefundTag]);
    final b = tx('Trop-perçu', 2500, DateTime(2026, 10, 1),
        tags: [expectedRefundTag]);
    final c = tx('Annulation', 4000, DateTime(2026, 12, 2),
        tags: [expectedRefundTag]);
    final states = expectedRefunds(transactions: [
      a,
      b,
      c,
      tx('Remb', 4000, DateTime(2026, 12, 5), type: TransactionType.refund),
    ], now: now);
    expect({for (final s in states) s.expense.description: s.state}, {
      'Trop-perçu': RefundState.missing,
      'Retour colis': RefundState.received,
      'Annulation': RefundState.waiting,
    });
    expect(
        NotificationRules.checkRefunds(transactions: [a, b], now: now),
        hasLength(1));
  });

  test('note : au moins trois parties, une grosse dette la fait baisser', () {
    final list = [
      for (var m = 8; m <= 12; m++) ...[
        tx('Salaire', 200000, DateTime(2026, m, 1),
            type: TransactionType.income),
        tx('Courses', 150000, DateTime(2026, m, 2), category: 'Courses'),
      ]
    ];
    FinancialScore score(int debt) => FinancialScore.compute(
        transactions: list,
        debtCents: debt,
        monthlyBudgets: {'Courses': 1600},
        availableCents: 150000,
        now: now)!;
    expect(score(0).parts.length, 4);
    expect(score(2000000).total, lessThan(score(0).total));
    expect(score(2000000).advice, isNotEmpty);
    expect(
        FinancialScore.history(
            transactions: list,
            debtCents: 0,
            monthlyBudgets: const {},
            now: now),
        hasLength(5));
  });
}
