/// Outils financiers contrôlés pour l'IA locale de KALIX.
///
/// Le modèle d'IA (quand il est présent) n'a **aucun accès direct à la base
/// de données ni aux services**. Il interroge ces outils, qui sont les seuls
/// à lire les données financières de KALIX. C'est la source de vérité : le
/// modèle ne calcule ni n'invente les soldes officiels.
///
/// Chaque outil prend les données dont il a besoin et retourne un résultat
/// structuré et vérifiable. Aucun appel réseau n'est effectué.
library;

import '../finance_service.dart';
import '../goal_service.dart';
import '../app_scope.dart';
import '../../models/transaction.dart';

/// Résultat d'un outil : solde sur une période.
class BalanceResult {
  final int incomeCents;
  final int expenseCents;
  final int balanceCents;
  final int transactionCount;
  final DateTime month;

  BalanceResult({
    required this.incomeCents,
    required this.expenseCents,
    required this.balanceCents,
    required this.transactionCount,
    required this.month,
  });

  double get incomeEuros => incomeCents / 100.0;
  double get expenseEuros => expenseCents / 100.0;
  double get balanceEuros => balanceCents / 100.0;
}

/// Résultat d'un outil : dépenses par catégorie.
class CategorySpendingResult {
  final List<CategorySpending> items;
  final int totalCents;

  CategorySpendingResult({required this.items, required this.totalCents});

  double get totalEuros => totalCents / 100.0;
}

/// Une catégorie avec son montant.
class CategorySpending {
  final String category;
  final int amountCents;
  final double share; // 0 à 1, par rapport au total

  CategorySpending({
    required this.category,
    required this.amountCents,
    required this.share,
  });

  double get amountEuros => amountCents / 100.0;
}

/// Résultat d'un outil : comparaison de deux mois.
class MonthComparisonResult {
  final DateTime currentMonth;
  final DateTime previousMonth;
  final int currentIncomeCents;
  final int currentExpenseCents;
  final int previousIncomeCents;
  final int previousExpenseCents;

  MonthComparisonResult({
    required this.currentMonth,
    required this.previousMonth,
    required this.currentIncomeCents,
    required this.currentExpenseCents,
    required this.previousIncomeCents,
    required this.previousExpenseCents,
  });

  double get currentBalanceEuros =>
      (currentIncomeCents - currentExpenseCents) / 100.0;
  double get currentIncomeEuros => currentIncomeCents / 100.0;
  double get currentExpenseEuros => currentExpenseCents / 100.0;
  double get previousIncomeEuros => previousIncomeCents / 100.0;
  double get previousExpenseEuros => previousExpenseCents / 100.0;
  double get previousBalanceEuros =>
      (previousIncomeCents - previousExpenseCents) / 100.0;

  /// Variation des dépenses (positif = augmentation).
  double? get expenseVariation {
    if (previousExpenseCents <= 0) return null;
    return (currentExpenseCents - previousExpenseCents) / previousExpenseCents;
  }
}

/// Résultat d'un outil : objectifs d'épargne.
class GoalProgressResult {
  final List<GoalProgress> items;
  final int totalTargetCents;
  final int totalSavedCents;

  GoalProgressResult({
    required this.items,
    required this.totalTargetCents,
    required this.totalSavedCents,
  });

  double get overallProgress =>
      totalTargetCents > 0 ? totalSavedCents / totalTargetCents : 0.0;
}

/// Progression d'un objectif.
class GoalProgress {
  final String id;
  final String name;
  final int targetCents;
  final int savedCents;
  final double progress; // 0 à 1
  final bool isCompleted;

  GoalProgress({
    required this.id,
    required this.name,
    required this.targetCents,
    required this.savedCents,
    required this.progress,
    required this.isCompleted,
  });

  double get savedEuros => savedCents / 100.0;
  double get targetEuros => targetCents / 100.0;
}

/// Ensemble d'outils financiers contrôlés, injectables pour les tests.
class FinanceTools {
  FinanceTools._();
  static final FinanceTools instance = FinanceTools._();

  /// Solde du mois spécifié (année/mois).
  Future<BalanceResult> balanceForMonth({
    required int year,
    required int month,
    String? userId,
  }) async {
    userId ??= AppScope.activeUserId;
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 1);
    final summary = await FinanceService.getSummaryForRange(start, end,
        userId: userId);
    return BalanceResult(
      incomeCents: (summary.income * 100).round(),
      expenseCents: (summary.expenses * 100).round(),
      balanceCents: (summary.balance * 100).round(),
      transactionCount: summary.allTransactions.length,
      month: start,
    );
  }

  /// Dépenses par catégorie pour le mois spécifié.
  Future<CategorySpendingResult> spendingByCategory({
    required int year,
    required int month,
    String? userId,
  }) async {
    userId ??= AppScope.activeUserId;
    final all = await FinanceService.getTransactions(userId: userId);
    final monthTx = all.where((t) {
      return t.date.year == year && t.date.month == month &&
          t.type == TransactionType.expense;
    }).toList();

    final byCat = <String, int>{};
    int total = 0;
    for (final t in monthTx) {
      byCat[t.category] = (byCat[t.category] ?? 0) + t.amountCents;
      total += t.amountCents;
    }

    final items = byCat.entries.map((e) {
      return CategorySpending(
        category: e.key,
        amountCents: e.value,
        share: total > 0 ? e.value / total : 0.0,
      );
    }).toList()
      ..sort((a, b) => b.amountCents.compareTo(a.amountCents));

    return CategorySpendingResult(items: items, totalCents: total);
  }

  /// Résumé mensuel complet (revenus, dépenses, solde, taux d'épargne).
  Future<BalanceResult> monthlySummary({
    required int year,
    required int month,
    String? userId,
  }) async {
    userId ??= AppScope.activeUserId;
    return balanceForMonth(year: year, month: month, userId: userId);
  }

  /// Compare le mois spécifié avec le mois précédent.
  Future<MonthComparisonResult> compareWithPreviousMonth({
    required int year,
    required int month,
    String? userId,
  }) async {
    userId ??= AppScope.activeUserId;
    final current = DateTime(year, month, 1);
    final previous = DateTime(year, month - 1, 1);

    final currentSummary = await FinanceService.getSummaryForRange(
      current, DateTime(year, month + 1, 1), userId: userId);
    final previousSummary = await FinanceService.getSummaryForRange(
      previous, current, userId: userId);

    return MonthComparisonResult(
      currentMonth: current,
      previousMonth: previous,
      currentIncomeCents: (currentSummary.income * 100).round(),
      currentExpenseCents: (currentSummary.expenses * 100).round(),
      previousIncomeCents: (previousSummary.income * 100).round(),
      previousExpenseCents: (previousSummary.expenses * 100).round(),
    );
  }

  /// Progression des objectifs d'épargne.
  Future<GoalProgressResult> goalsProgress({
    String? userId,
  }) async {
    userId ??= AppScope.activeUserId;
    final goals = await GoalService.getGoals(userId: userId);
    final items = goals.map((g) {
      final progress = g.targetCents > 0 ? g.savedCents / g.targetCents : 0.0;
      return GoalProgress(
        id: g.id,
        name: g.name,
        targetCents: g.targetCents,
        savedCents: g.savedCents,
        progress: progress,
        isCompleted: g.isCompleted,
      );
    }).toList()
      ..sort((a, b) => b.progress.compareTo(a.progress));

    final totalTarget = items.fold(0, (s, g) => s + g.targetCents);
    final totalSaved = items.fold(0, (s, g) => s + g.savedCents);

    return GoalProgressResult(
      items: items,
      totalTargetCents: totalTarget,
      totalSavedCents: totalSaved,
    );
  }
}
