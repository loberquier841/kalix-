import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/recurring_transaction.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/subscription_suggestion_service.dart';

void main() {
  final now = DateTime(2026, 12, 16);
  Transaction pay(int month, {String id = 'n'}) => Transaction(
        id: '$id$month',
        amountCents: 1349,
        category: 'Loisirs',
        description: 'Netflix',
        date: DateTime(2026, month, 5),
        type: TransactionType.expense,
      );

  test('trois paiements mensuels donnent une suggestion datée dans le futur', () {
    final found = SubscriptionSuggestionService.suggest(
      transactions: [pay(10), pay(11), pay(12)],
      rules: const [],
      now: now,
    ).single;
    expect(found.amountCents, 1349);
    expect(found.frequency, RecurrenceFrequency.monthly);
    expect(found.nextDate, DateTime(2027, 1, 5));
  });

  test('un abonnement déjà en récurrence n’est pas reproposé', () {
    final rule = RecurringTransaction(
      id: 'r',
      name: 'Netflix',
      amountCents: 1349,
      category: 'Loisirs',
      type: TransactionType.expense,
      accountId: 'default',
      frequency: RecurrenceFrequency.monthly,
      startDate: now,
      nextGenerationDate: now,
      userId: 'primary',
      createdAt: now,
      updatedAt: now,
    );
    expect(
      SubscriptionSuggestionService.suggest(
          transactions: [pay(10), pay(11), pay(12)], rules: [rule], now: now),
      isEmpty,
    );
  });

  test('les opérations générées par une récurrence ne comptent pas', () {
    expect(
      SubscriptionSuggestionService.suggest(
        transactions: [for (final m in [10, 11, 12]) pay(m, id: 'rec_')],
        rules: const [],
        now: now,
      ),
      isEmpty,
    );
  });
}
