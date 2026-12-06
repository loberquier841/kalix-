import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/report_service.dart';

Transaction _transaction({
  required double amount,
  required DateTime date,
  TransactionType type = TransactionType.expense,
}) {
  return Transaction(
    id: '${date.microsecondsSinceEpoch}-$amount-${type.name}',
    amount: amount,
    category: 'Divers',
    description: '',
    date: date,
    type: type,
  );
}

void main() {
  group('ReportService.monthlyTotals', () {
    test('renvoie les mois demandés, du plus ancien au plus récent', () {
      final result = ReportService.monthlyTotals(
        transactions: const [],
        endMonth: DateTime(2026, 3),
        count: 3,
      );

      expect(result.map((m) => m.month), [
        DateTime(2026, 1),
        DateTime(2026, 2),
        DateTime(2026, 3),
      ]);
    });

    test('agrège revenus et dépenses par mois', () {
      final result = ReportService.monthlyTotals(
        transactions: [
          _transaction(
            amount: 100,
            date: DateTime(2026, 2, 2),
            type: TransactionType.income,
          ),
          _transaction(
            amount: 40,
            date: DateTime(2026, 2, 5),
            type: TransactionType.expense,
          ),
          _transaction(
            amount: 25,
            date: DateTime(2026, 2, 9),
            type: TransactionType.expense,
          ),
          _transaction(
            amount: 70,
            date: DateTime(2026, 3, 1),
            type: TransactionType.income,
          ),
        ],
        endMonth: DateTime(2026, 3),
        count: 3,
      );

      expect(result[0].income, 0);
      expect(result[0].expenses, 0);

      expect(result[1].income, 100);
      expect(result[1].expenses, 65);
      expect(result[1].balance, 35);

      expect(result[2].income, 70);
      expect(result[2].expenses, 0);
    });

    test('ignore les transferts, qui ne sont ni revenus ni dépenses', () {
      final result = ReportService.monthlyTotals(
        transactions: [
          _transaction(
            amount: 500,
            date: DateTime(2026, 3, 4),
            type: TransactionType.transfer,
          ),
        ],
        endMonth: DateTime(2026, 3),
        count: 1,
      );

      expect(result.single.income, 0);
      expect(result.single.expenses, 0);
    });

    test('franchit correctement le changement d’année', () {
      final result = ReportService.monthlyTotals(
        transactions: const [],
        endMonth: DateTime(2026, 2),
        count: 4,
      );

      expect(result.map((m) => m.month), [
        DateTime(2025, 11),
        DateTime(2025, 12),
        DateTime(2026, 1),
        DateTime(2026, 2),
      ]);
    });

    test('un nombre de mois nul ou négatif renvoie une liste vide', () {
      expect(
        ReportService.monthlyTotals(
          transactions: const [],
          endMonth: DateTime(2026, 3),
          count: 0,
        ),
        isEmpty,
      );
      expect(
        ReportService.monthlyTotals(
          transactions: const [],
          endMonth: DateTime(2026, 3),
          count: -2,
        ),
        isEmpty,
      );
    });
  });
}
