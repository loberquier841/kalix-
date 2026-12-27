import 'dart:math' as math;

import '../models/recurring_transaction.dart';
import '../models/transaction.dart';

/// Note de santé financière sur 100, calculée sur l'appareil à partir des
/// trois derniers mois. Chaque partie est affichée : rien n'est caché.
class FinancialScore {
  final int total;
  final List<({String label, int points, int max})> parts;
  const FinancialScore(this.total, this.parts);

  /// Un ou deux conseils sur les parties les plus faibles, sans reproche.
  List<String> get advice {
    final weak = [
      for (final p in parts)
        if (p.points < p.max * 0.75) p
    ]..sort((a, b) => (a.points / a.max).compareTo(b.points / b.max));
    return [
      for (final p in weak.take(2))
        switch (p.label) {
          'Argent mis de côté' =>
            'Vise 20 % de tes revenus de côté : même un petit virement chaque '
                'mois fait monter la note.',
          'Poids des dettes' =>
            'Rembourser d’abord la dette la plus chère allège le plus vite ce '
                'poids.',
          'Réserve de précaution' =>
            'Une réserve de trois mois de dépenses évite le découvert en cas '
                'd’imprévu.',
          _ => 'Regarde le budget le plus souvent dépassé : un plafond plus '
              'réaliste est plus facile à tenir.',
        }
    ];
  }

  /// Note à la fin de chacun des [months] derniers mois, pour la courbe. Les
  /// dettes et le solde passés sont inconnus : on reprend ceux d'aujourd'hui.
  static List<({DateTime month, int total})> history({
    required List<Transaction> transactions,
    required int debtCents,
    required Map<String, double> monthlyBudgets,
    required DateTime now,
    int months = 6,
  }) {
    final out = <({DateTime month, int total})>[];
    for (var i = months - 1; i >= 0; i--) {
      final end = i == 0 ? now : DateTime(now.year, now.month - i + 1, 0, 23, 59);
      final score = compute(
          transactions: transactions,
          debtCents: debtCents,
          monthlyBudgets: monthlyBudgets,
          now: end);
      if (score != null) {
        out.add((month: DateTime(end.year, end.month), total: score.total));
      }
    }
    return out;
  }

  /// Null tant qu'aucun revenu n'est saisi : pas de note inventée.
  static FinancialScore? compute({
    required List<Transaction> transactions,
    required int debtCents,
    required Map<String, double> monthlyBudgets,
    required DateTime now,
    int? availableCents,
  }) {
    final from = DateTime(now.year, now.month - 2);
    var income = 0.0, expenses = 0.0;
    final months = <int>{};
    final spent = <(String, int), double>{};
    for (final t in transactions) {
      if (t.isDeleted || t.date.isBefore(from) || t.date.isAfter(now)) continue;
      final month = t.date.year * 12 + t.date.month;
      if (t.type == TransactionType.income) {
        income += t.amount.abs();
        months.add(month);
      } else if (t.type == TransactionType.expense) {
        expenses += t.amount.abs();
        months.add(month);
        spent[(t.category, month)] =
            (spent[(t.category, month)] ?? 0) + t.amount.abs();
      }
    }
    if (income <= 0) return null;

    final rate = ((income - expenses) / income).clamp(0.0, 0.2);
    final yearlyIncome = income / months.length * 12;
    final debtShare = (debtCents / 100 / yearlyIncome).clamp(0.0, 1.0);
    final parts = <({String label, int points, int max})>[
      (label: 'Argent mis de côté', points: (rate / 0.2 * 40).round(), max: 40),
      (label: 'Poids des dettes', points: ((1 - debtShare) * 30).round(), max: 30),
    ];
    // Réserve de précaution : trois mois de dépenses d'avance = note pleine.
    // Sans compte renseigné, le solde est inconnu : la partie est omise.
    if (availableCents != null && expenses > 0 && months.isNotEmpty) {
      final monthly = expenses / months.length;
      final covered = (availableCents / 100 / monthly).clamp(0.0, 3.0);
      parts.add((
        label: 'Réserve de précaution',
        points: (covered / 3 * 20).round(),
        max: 20
      ));
    }
    var checked = 0, held = 0;
    for (final entry in spent.entries) {
      final budget = monthlyBudgets[entry.key.$1] ?? 0;
      if (budget <= 0) continue;
      checked++;
      if (entry.value <= budget) held++;
    }
    if (checked > 0) {
      parts.add((
        label: 'Budgets respectés',
        points: (held / checked * 30).round(),
        max: 30
      ));
    }
    final points = parts.fold(0, (s, p) => s + p.points);
    final max = parts.fold(0, (s, p) => s + p.max);
    return FinancialScore((points * 100 / max).round(), parts);
  }
}

/// « Et si ? » : total après [months] mois en mettant [monthlyCents] de côté.
int simulateSavings(int monthlyCents, int months, {double yearlyRate = 0}) {
  if (yearlyRate <= 0) return monthlyCents * months;
  final r = yearlyRate / 12;
  return (monthlyCents * (math.pow(1 + r, months) - 1) / r).round();
}

/// Coût ramené au mois d'une dépense récurrente.
int monthlyCostCents(RecurringTransaction r) {
  final a = r.amountCents.abs();
  return switch (r.frequency) {
    RecurrenceFrequency.daily => (a * 365 / 12).round(),
    RecurrenceFrequency.weekly => (a * 52 / 12).round(),
    RecurrenceFrequency.monthly => a,
    RecurrenceFrequency.yearly => (a / 12).round(),
  };
}
