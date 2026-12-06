import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/recurring_expense_service.dart';

Transaction _expense({
  required double amount,
  required DateTime date,
  String description = 'Loyer',
  String category = 'Logement',
  TransactionType type = TransactionType.expense,
  bool isDeleted = false,
}) {
  return Transaction(
    id: '${date.microsecondsSinceEpoch}-$amount',
    amount: amount,
    category: category,
    description: description,
    date: date,
    type: type,
    isDeleted: isDeleted,
  );
}

void main() {
  group('RecurringExpenseService.detect', () {
    test('détecte un loyer mensuel régulier', () {
      final result = RecurringExpenseService.detect(
        [
          _expense(amount: 800, date: DateTime(2026, 1, 5)),
          _expense(amount: 800, date: DateTime(2026, 2, 5)),
          _expense(amount: 800, date: DateTime(2026, 3, 5)),
        ],
        now: DateTime(2026, 3, 31),
      );

      expect(result, hasLength(1));
      expect(result.single.label, 'Loyer');
      expect(result.single.frequency, RecurrenceFrequency.monthly);
      expect(result.single.occurrences, 3);
      expect(result.single.amount, 800);
      expect(result.single.monthlyCost, 800);
    });

    test('ramène une dépense annuelle à un coût mensuel', () {
      final result = RecurringExpenseService.detect(
        [
          _expense(
            amount: 300,
            date: DateTime(2024, 6, 1),
            description: 'Assurance habitation',
            category: 'Assurance',
          ),
          _expense(
            amount: 300,
            date: DateTime(2025, 6, 1),
            description: 'Assurance habitation',
            category: 'Assurance',
          ),
        ],
        now: DateTime(2026, 3, 31),
        lookbackMonths: 24,
      );

      expect(result, hasLength(1));
      expect(result.single.frequency, RecurrenceFrequency.annual);
      expect(result.single.monthlyCost, closeTo(25, 0.001));
    });

    test('ignore les revenus et les transferts', () {
      final result = RecurringExpenseService.detect(
        [
          _expense(
            amount: 2500,
            date: DateTime(2026, 1, 2),
            description: 'Salaire',
            category: 'Salaire',
            type: TransactionType.income,
          ),
          _expense(
            amount: 2500,
            date: DateTime(2026, 2, 2),
            description: 'Salaire',
            category: 'Salaire',
            type: TransactionType.income,
          ),
          _expense(
            amount: 200,
            date: DateTime(2026, 1, 3),
            description: 'Virement',
            type: TransactionType.transfer,
          ),
          _expense(
            amount: 200,
            date: DateTime(2026, 2, 3),
            description: 'Virement',
            type: TransactionType.transfer,
          ),
        ],
        now: DateTime(2026, 3, 31),
      );

      expect(result, isEmpty);
    });

    test('ignore une dépense supprimée', () {
      final result = RecurringExpenseService.detect(
        [
          _expense(amount: 800, date: DateTime(2026, 1, 5)),
          _expense(amount: 800, date: DateTime(2026, 2, 5), isDeleted: true),
        ],
        now: DateTime(2026, 3, 31),
      );

      expect(result, isEmpty);
    });

    test('ignore des intervalles irréguliers', () {
      final result = RecurringExpenseService.detect(
        [
          _expense(amount: 50, date: DateTime(2026, 1, 10)),
          _expense(amount: 50, date: DateTime(2026, 2, 20)),
          _expense(amount: 50, date: DateTime(2026, 4, 15)),
        ],
        now: DateTime(2026, 4, 30),
      );

      expect(result, isEmpty);
    });

    test('ignore des montants trop différents chez le même commerçant', () {
      final result = RecurringExpenseService.detect(
        [
          _expense(
            amount: 10,
            date: DateTime(2026, 1, 10),
            description: 'Boulangerie',
            category: 'Alimentation',
          ),
          _expense(
            amount: 50,
            date: DateTime(2026, 2, 10),
            description: 'Boulangerie',
            category: 'Alimentation',
          ),
        ],
        now: DateTime(2026, 2, 28),
      );

      expect(result, isEmpty);
    });

    test('ne regarde pas au-delà de la période demandée', () {
      final result = RecurringExpenseService.detect(
        [
          _expense(amount: 800, date: DateTime(2023, 1, 5)),
          _expense(amount: 800, date: DateTime(2023, 2, 5)),
        ],
        now: DateTime(2026, 3, 31),
        lookbackMonths: 12,
      );

      expect(result, isEmpty);
    });

    test('trie les récurrences du coût mensuel le plus élevé au plus faible',
        () {
      final result = RecurringExpenseService.detect(
        [
          _expense(
            amount: 800,
            date: DateTime(2026, 1, 5),
            description: 'Loyer',
          ),
          _expense(
            amount: 800,
            date: DateTime(2026, 2, 5),
            description: 'Loyer',
          ),
          _expense(
            amount: 15,
            date: DateTime(2026, 1, 8),
            description: 'Streaming',
            category: 'Abonnements',
          ),
          _expense(
            amount: 15,
            date: DateTime(2026, 2, 8),
            description: 'Streaming',
            category: 'Abonnements',
          ),
        ],
        now: DateTime(2026, 2, 28),
      );

      expect(result.map((r) => r.label), ['Loyer', 'Streaming']);
    });
  });
}
