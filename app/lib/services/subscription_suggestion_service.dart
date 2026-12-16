import '../models/recurring_transaction.dart';
import '../models/transaction.dart';
import 'recurring_expense_service.dart' as detection;
import 'transaction_rule_service.dart';

/// Abonnement repéré dans les dépenses, prêt à devenir une récurrence.
class SubscriptionSuggestion {
  final String name;
  final String category;
  final int amountCents;
  final RecurrenceFrequency frequency;

  /// Première échéance à créer, toujours après aujourd'hui : les paiements
  /// passés existent déjà et ne doivent pas être recréés.
  final DateTime nextDate;

  const SubscriptionSuggestion({
    required this.name,
    required this.category,
    required this.amountCents,
    required this.frequency,
    required this.nextDate,
  });
}

class SubscriptionSuggestionService {
  SubscriptionSuggestionService._();

  static List<SubscriptionSuggestion> suggest({
    required List<Transaction> transactions,
    required List<RecurringTransaction> rules,
    required DateTime now,
  }) {
    String key(String text) => TransactionRuleService.normalizeMerchant(text);
    final known = {
      for (final rule in rules) ...[
        key(rule.name),
        if (rule.description != null) key(rule.description!),
      ],
    };
    final today = DateTime(now.year, now.month, now.day);
    final result = <SubscriptionSuggestion>[];
    for (final found in detection.RecurringExpenseService.detect(
      transactions.where((t) => !t.id.startsWith('rec_')).toList(),
      now: now,
    )) {
      if (known.contains(key(found.label))) continue;
      final frequency = switch (found.frequency) {
        detection.RecurrenceFrequency.weekly => RecurrenceFrequency.weekly,
        detection.RecurrenceFrequency.monthly => RecurrenceFrequency.monthly,
        detection.RecurrenceFrequency.annual => RecurrenceFrequency.yearly,
        // Les récurrences KALIX n'ont pas de rythme trimestriel.
        detection.RecurrenceFrequency.quarterly => null,
      };
      if (frequency == null) continue;
      final last = found.lastDate;
      DateTime occurrence(int n) {
        if (frequency == RecurrenceFrequency.weekly) {
          return DateTime(last.year, last.month, last.day + 7 * n);
        }
        final months = frequency == RecurrenceFrequency.yearly ? 12 * n : n;
        final lastDay = DateTime(last.year, last.month + months + 1, 0).day;
        return DateTime(last.year, last.month + months,
            last.day > lastDay ? lastDay : last.day);
      }

      var n = 1;
      while (!occurrence(n).isAfter(today)) {
        n++;
      }
      result.add(SubscriptionSuggestion(
        name: found.label,
        category: found.category,
        amountCents: (found.amount.abs() * 100).round(),
        frequency: frequency,
        nextDate: occurrence(n),
      ));
    }
    return result;
  }
}
