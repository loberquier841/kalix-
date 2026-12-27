import '../models/money.dart';
import '../models/recurring_transaction.dart';
import '../models/transaction.dart';

/// Coût sur un an des dépenses régulières actives.
int yearlyRecurringCents(Iterable<RecurringTransaction> rules) {
  var total = 0;
  for (final r in rules) {
    if (!r.isActive || r.isDeleted || r.type != TransactionType.expense) {
      continue;
    }
    total += r.amountCents.abs() *
        switch (r.frequency) {
          RecurrenceFrequency.daily => 365,
          RecurrenceFrequency.weekly => 52,
          RecurrenceFrequency.monthly => 12,
          RecurrenceFrequency.yearly => 1,
        };
  }
  return total;
}

/// Une phrase qui dit où en sont les budgets du mois, ou `null` sans budget.
String? budgetSentence(
    Map<String, double> spent, Map<String, double> budgets) {
  final set = {
    for (final e in budgets.entries)
      if (e.value > 0) e.key: e.value
  };
  if (set.isEmpty) return null;
  String euros(double v) =>
      '${Money.fromEuros(v).format(group: true)} ${Money.symbol}';
  final over = [
    for (final e in set.entries)
      if ((spent[e.key] ?? 0) > e.value)
        '${e.key} (dépassé de ${euros((spent[e.key] ?? 0) - e.value)})'
  ];
  if (over.isNotEmpty) {
    return 'Ce mois-ci, attention à ${over.join(', ')}. '
        '${over.length == set.length ? '' : 'Le reste tient.'}'.trim();
  }
  final tight = set.entries.reduce((a, b) =>
      a.value - (spent[a.key] ?? 0) <= b.value - (spent[b.key] ?? 0) ? a : b);
  return 'Ce mois-ci tout tient. Le plus juste : ${tight.key}, il reste '
      '${euros(tight.value - (spent[tight.key] ?? 0))}.';
}

/// Jours avant de dépasser [budget] au rythme actuel, ou `null` si le mois
/// tient (ou s'il est trop tôt pour le dire : moins de cinq jours).
int? daysBeforeOverrun(double spent, double budget, DateTime now) {
  if (budget <= 0 || spent <= 0 || spent >= budget || now.day < 5) return null;
  final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
  final perDay = spent / now.day;
  if (perDay * daysInMonth <= budget) return null;
  return ((budget - spent) / perDay).ceil();
}
