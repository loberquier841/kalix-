import '../models/transaction.dart';
import 'insight_service.dart';
import 'report_service.dart';
import 'transaction_rule_service.dart';

/// Dépense récurrente détectée dans l'historique local.
///
/// Aucune donnée n'est devinée : une dépense n'est retenue que si le même
/// libellé normalisé et le même montant apparaissent sur au moins deux mois
/// distincts (voir [TransactionRuleService.detectRecurring]).
class RecurringExpense {
  final String label;
  final String category;

  /// Montant mensuel estimé, en centimes entiers.
  final int monthlyCents;

  /// Nombre d'occurrences observées.
  final int occurrences;

  final DateTime lastDate;

  const RecurringExpense({
    required this.label,
    required this.category,
    required this.monthlyCents,
    required this.occurrences,
    required this.lastDate,
  });
}

/// Niveau de santé financière, dérivé de critères explicites.
enum FinancialHealth {
  solid,
  correct,
  fragile,
  critical;

  String get label {
    switch (this) {
      case FinancialHealth.solid:
        return 'Solide';
      case FinancialHealth.correct:
        return 'Correcte';
      case FinancialHealth.fragile:
        return 'Fragile';
      case FinancialHealth.critical:
        return 'À surveiller';
    }
  }
}

/// Résultat complet de l'analyse locale d'un mois.
class AiAnalysis {
  final DateTime month;
  final PeriodReport report;
  final List<Insight> insights;
  final List<RecurringExpense> recurring;
  final int recurringMonthlyCents;
  final int potentialSavingsCents;

  /// Score indicatif 0-100, calculé par règles explicites (pas de modèle
  /// opaque, pas de donnée envoyée à l'extérieur).
  final int healthScore;

  /// Budget global mensuel en euros, `null` lorsqu'aucun budget n'est défini.
  ///
  /// Le stockage actuel des budgets est encore exprimé en euros ; la valeur
  /// n'est donc pas convertie ici pour ne pas fausser l'affichage existant.
  final double? globalBudget;

  const AiAnalysis({
    required this.month,
    required this.report,
    required this.insights,
    required this.recurring,
    required this.recurringMonthlyCents,
    required this.potentialSavingsCents,
    required this.healthScore,
    required this.globalBudget,
  });

  bool get hasData => report.income != 0 || report.expenses != 0;

  FinancialHealth get health {
    if (healthScore >= 80) return FinancialHealth.solid;
    if (healthScore >= 60) return FinancialHealth.correct;
    if (healthScore >= 40) return FinancialHealth.fragile;
    return FinancialHealth.critical;
  }

  /// Part du budget global consommée, ou `null` sans budget défini.
  double? get budgetUsage {
    final budget = globalBudget;
    if (budget == null || budget <= 0) return null;
    return report.expenses / budget;
  }

  /// Reste disponible sur le budget global, ou `null` sans budget.
  double? get budgetRemaining {
    final budget = globalBudget;
    if (budget == null || budget <= 0) return null;
    return budget - report.expenses;
  }
}

/// Moteur d'analyse local du module TENΛ IA.
///
/// Le service ne réalise aucun appel réseau : il compose les règles métier
/// existantes ([ReportService], [InsightService], [TransactionRuleService])
/// pour produire des constats vérifiables sur les données SQLite de la
/// personne. Les montants restent manipulés en euros dans le modèle
/// [Transaction] actuel ; les calculs récurrents et d'économies sont, eux,
/// exprimés en centimes entiers.
class AiAnalysisService {
  const AiAnalysisService._();

  /// Construit l'analyse du mois [month].
  ///
  /// [globalBudget] provient de `BudgetService.getGlobalBudget`. Il est
  /// facultatif : sans budget, les constats de budget sont simplement omis.
  static AiAnalysis build({
    required DateTime month,
    required List<Transaction> transactions,
    double? globalBudget,
  }) {
    final previous = DateTime(month.year, month.month - 1);
    final previousTransactions = transactions.where((t) {
      return t.date.year == previous.year && t.date.month == previous.month;
    });

    double previousExpenses = 0;
    double previousIncome = 0;
    for (final transaction in previousTransactions) {
      if (transaction.type == TransactionType.expense) {
        previousExpenses += transaction.amount;
      } else if (transaction.type == TransactionType.income ||
          transaction.type == TransactionType.refund) {
        previousIncome += transaction.amount;
      }
    }

    final report = ReportService.build(
      month: month,
      transactions: transactions,
      previousExpenses: previousExpenses,
      previousIncome: previousIncome,
      comparedMonths: ReportService.countMonthsWithData(transactions),
    );

    final insights = InsightService.analyze(
      month: month,
      transactions: transactions,
      report: report,
    );

    final recurring = _detectRecurring(transactions);
    final recurringTotal = recurring.fold<int>(
      0,
      (sum, item) => sum + item.monthlyCents,
    );

    final potentialSavings = _savingsFromTopCategory(report);
    final score = _healthScore(report, globalBudget);

    return AiAnalysis(
      month: month,
      report: report,
      insights: insights,
      recurring: recurring,
      recurringMonthlyCents: recurringTotal,
      potentialSavingsCents: potentialSavings,
      healthScore: score,
      globalBudget: (globalBudget != null && globalBudget > 0)
          ? globalBudget
          : null,
    );
  }

  /// Dépenses récurrentes, les plus lourdes d'abord.
  static List<RecurringExpense> _detectRecurring(
    List<Transaction> transactions,
  ) {
    final expenses = transactions
        .where((t) => t.type == TransactionType.expense && !t.isDeleted)
        .toList();

    final groups = TransactionRuleService.detectRecurring(expenses);

    final result = <RecurringExpense>[];
    for (final group in groups) {
      if (group.isEmpty) continue;

      // La dernière occurrence donne le libellé le plus récent ; la moyenne du
      // groupe lisse une éventuelle variation de quelques centimes.
      final sorted = List<Transaction>.from(group)
        ..sort((a, b) => b.date.compareTo(a.date));
      final latest = sorted.first;

      int totalCents = 0;
      for (final transaction in sorted) {
        totalCents += (transaction.amount.abs() * 100).round();
      }
      final averageCents = (totalCents / sorted.length).round();

      result.add(
        RecurringExpense(
          label: latest.description.trim().isEmpty
              ? latest.category
              : latest.description.trim(),
          category: latest.category,
          monthlyCents: averageCents,
          occurrences: sorted.length,
          lastDate: latest.date,
        ),
      );
    }

    result.sort((a, b) => b.monthlyCents.compareTo(a.monthlyCents));
    return result;
  }

  /// Économie mensuelle réaliste : 10 % du poste de dépense le plus lourd.
  static int _savingsFromTopCategory(PeriodReport report) {
    if (report.topCategories.isEmpty) return 0;

    final topCents =
        (report.topCategories.first.total.abs() * 100).round();

    return (topCents * 0.10).round();
  }

  /// Score de santé financière, borné à [0, 100].
  ///
  /// Chaque pénalité correspond à un fait mesurable :
  /// - dépenses supérieures aux revenus ;
  /// - taux d'épargne inférieur à 20 % (ou 10 %) quand un revenu existe ;
  /// - budget global dépassé ou consommé à plus de 90 % ;
  /// - plus de la moitié des dépenses concentrées sur un seul poste.
  static int _healthScore(PeriodReport report, double? globalBudget) {
    var score = 100;

    if (report.income <= 0 && report.expenses > 0) {
      score -= 30;
    }

    if (report.balance < 0) {
      score -= 30;
    } else if (report.income > 0) {
      if (report.savingsRate < 0.10) {
        score -= 20;
      } else if (report.savingsRate < 0.20) {
        score -= 10;
      }
    }

    if (globalBudget != null && globalBudget > 0) {
      final usage = report.expenses / globalBudget;
      if (usage > 1) {
        score -= 25;
      } else if (usage >= 0.9) {
        score -= 10;
      }
    }

    if (report.topCategories.isNotEmpty &&
        report.topCategories.first.share >= 0.5) {
      score -= 10;
    }

    if (score < 0) return 0;
    if (score > 100) return 100;
    return score;
  }
}
