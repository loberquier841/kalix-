import 'date_text.dart';
import 'transaction.dart';

enum BudgetPeriod {
  weekly('par semaine', 'cette semaine'),
  yearly('par an', 'cette année');

  const BudgetPeriod(this.label, this.currentLabel);

  final String label;
  final String currentLabel;
}

/// Plafond de dépenses d'une catégorie sur une semaine ou une année civile,
/// indépendant des budgets mensuels.
class PeriodBudget {
  final String id;
  final String category;
  final BudgetPeriod period;
  final int amountCents;

  const PeriodBudget({
    required this.id,
    required this.category,
    required this.period,
    required this.amountCents,
  });

  /// Dépenses de la catégorie dans la semaine (lundi à dimanche) ou l'année
  /// qui contient [now].
  int spentCents(Iterable<Transaction> transactions, DateTime now) {
    final DateTime from;
    final DateTime until;
    switch (period) {
      case BudgetPeriod.weekly:
        from = DateTime(now.year, now.month, now.day - DateText.daysSinceWeekStart(now));
        until = DateTime(from.year, from.month, from.day + 7);
      case BudgetPeriod.yearly:
        from = DateTime(now.year);
        until = DateTime(now.year + 1);
    }
    var total = 0;
    for (final t in transactions) {
      if (t.isDeleted ||
          t.type != TransactionType.expense ||
          t.category != category ||
          t.date.isBefore(from) ||
          !t.date.isBefore(until)) {
        continue;
      }
      total += t.amountCents.abs();
    }
    return total;
  }
}
