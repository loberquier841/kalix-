import '../models/transaction.dart';
import 'transaction_rule_service.dart';

/// Fréquence estimée d'une dépense récurrente.
enum RecurrenceFrequency {
  weekly('Hebdomadaire'),
  monthly('Mensuelle'),
  quarterly('Trimestrielle'),
  annual('Annuelle');

  final String label;

  const RecurrenceFrequency(this.label);
}

/// Dépense qui revient à intervalle régulier, calculée depuis les
/// transactions réelles.
class RecurringExpense {
  final String label;
  final String category;
  final double amount;
  final RecurrenceFrequency frequency;
  final int occurrences;
  final DateTime lastDate;

  const RecurringExpense({
    required this.label,
    required this.category,
    required this.amount,
    required this.frequency,
    required this.occurrences,
    required this.lastDate,
  });

  /// Coût ramené au mois, pour comparer des fréquences différentes.
  double get monthlyCost {
    return switch (frequency) {
      RecurrenceFrequency.weekly => amount * 52 / 12,
      RecurrenceFrequency.monthly => amount,
      RecurrenceFrequency.quarterly => amount / 3,
      RecurrenceFrequency.annual => amount / 12,
    };
  }
}

/// Détecte les dépenses récurrentes sans créer de fausse règle.
///
/// Une dépense n'est retenue que si :
/// - il s'agit d'une dépense (les revenus et transferts sont exclus) ;
/// - le libellé normalisé revient au moins deux fois sur des mois distincts ;
/// - les montants restent proches (écart maximal [amountTolerance] par rapport
///   à la médiane), pour éviter de confondre un abonnement avec des achats
///   ponctuels chez le même commerçant ;
/// - l'intervalle moyen entre deux occurrences correspond à une fréquence
///   connue (hebdomadaire à annuelle).
class RecurringExpenseService {
  static const int defaultLookbackMonths = 12;

  static List<RecurringExpense> detect(
    List<Transaction> transactions, {
    DateTime? now,
    int lookbackMonths = defaultLookbackMonths,
    double amountTolerance = 0.15,
  }) {
    final reference = now ?? DateTime.now();
    final start = DateTime(
      reference.year,
      reference.month - lookbackMonths,
      1,
    );

    final groups = <String, List<Transaction>>{};

    for (final transaction in transactions) {
      if (transaction.type != TransactionType.expense) continue;
      if (transaction.isDeleted) continue;
      if (transaction.date.isBefore(start)) continue;
      if (transaction.date.isAfter(reference)) continue;

      final label = transaction.description.trim().isNotEmpty
          ? TransactionRuleService.normalizeMerchant(transaction.description)
          : TransactionRuleService.normalizeMerchant(transaction.category);

      if (label.isEmpty) continue;

      groups.putIfAbsent('$label|${transaction.category}', () => []).add(
            transaction,
          );
    }

    final result = <RecurringExpense>[];

    for (final group in groups.values) {
      final candidate = _buildRecurring(group, amountTolerance);
      if (candidate != null) result.add(candidate);
    }

    result.sort((a, b) => b.monthlyCost.compareTo(a.monthlyCost));

    return result;
  }

  static RecurringExpense? _buildRecurring(
    List<Transaction> group,
    double amountTolerance,
  ) {
    if (group.length < 2) return null;

    final sorted = [...group]..sort((a, b) => a.date.compareTo(b.date));

    final months = sorted
        .map((t) => '${t.date.year}-${t.date.month.toString().padLeft(2, '0')}')
        .toSet();

    if (months.length < 2) return null;

    final amounts = sorted.map((t) => t.amount).toList()..sort();
    final median = _median(amounts);

    if (median <= 0) return null;

    final consistent = sorted.where((t) {
      return (t.amount - median).abs() / median <= amountTolerance;
    }).toList();

    if (consistent.length < 2) return null;

    final consistentMonths = consistent
        .map((t) => '${t.date.year}-${t.date.month}')
        .toSet();

    if (consistentMonths.length < 2) return null;

    final gaps = <double>[];

    for (var index = 1; index < consistent.length; index++) {
      final days = consistent[index].date
          .difference(consistent[index - 1].date)
          .inDays
          .abs()
          .toDouble();
      if (days > 0) gaps.add(days);
    }

    if (gaps.isEmpty) return null;

    final averageGap = gaps.reduce((a, b) => a + b) / gaps.length;
    final frequency = _frequencyFor(averageGap, consistent.length);

    if (frequency == null) return null;

    final latest = consistent.last;

    return RecurringExpense(
      label: latest.description.trim().isNotEmpty
          ? latest.description.trim()
          : latest.category,
      category: latest.category,
      amount: _average(consistent.map((t) => t.amount)),
      frequency: frequency,
      occurrences: consistent.length,
      lastDate: latest.date,
    );
  }

  static RecurrenceFrequency? _frequencyFor(double averageGapDays, int count) {
    if (averageGapDays >= 5 && averageGapDays <= 10 && count >= 3) {
      return RecurrenceFrequency.weekly;
    }
    if (averageGapDays >= 25 && averageGapDays <= 40) {
      return RecurrenceFrequency.monthly;
    }
    if (averageGapDays >= 80 && averageGapDays <= 100) {
      return RecurrenceFrequency.quarterly;
    }
    if (averageGapDays >= 350 && averageGapDays <= 380) {
      return RecurrenceFrequency.annual;
    }
    return null;
  }

  static double _median(List<double> sortedValues) {
    final middle = sortedValues.length ~/ 2;

    if (sortedValues.length.isOdd) return sortedValues[middle];

    return (sortedValues[middle - 1] + sortedValues[middle]) / 2;
  }

  static double _average(Iterable<double> values) {
    var total = 0.0;
    var count = 0;

    for (final value in values) {
      total += value;
      count++;
    }

    return count == 0 ? 0 : total / count;
  }
}
