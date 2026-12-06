import '../models/finance_entry.dart';
import '../models/finance_summary.dart';
import '../services/budget_service.dart';
import '../services/database_service.dart';
import '../services/finance_service.dart';
import '../services/goal_service.dart';

class Finance360Snapshot {
  final FinanceSummary monthSummary;
  final int assetsCents;
  final int liabilitiesCents;
  final int netWorthCents;
  final int savingsGoalsCents;
  final double globalBudget;
  final List<FinanceEntry> entries;

  const Finance360Snapshot({
    required this.monthSummary,
    required this.assetsCents,
    required this.liabilitiesCents,
    required this.netWorthCents,
    required this.savingsGoalsCents,
    required this.globalBudget,
    required this.entries,
  });

  /// Part du patrimoine net couverte par l'épargne déjà mise de côté.
  double get savingsCoverage {
    if (netWorthCents <= 0) return 0;
    return savingsGoalsCents / netWorthCents;
  }
}

/// Agrège les données réelles locales (transactions, budgets, objectifs) et
/// les entrées de patrimoine saisies manuellement.
///
/// Aucune donnée n'est envoyée à un serveur : les comptes et actifs déclarés
/// sont stockés dans la base SQLite locale, chiffrés au repos.
class Finance360Service {
  static final DatabaseService _db = DatabaseService.instance;

  static Future<Finance360Snapshot> load(DateTime month, {String userId = 'primary'}) async {
    final monthSummary = await FinanceService.getSummaryForMonth(month, userId: userId);
    final entries = await _db.getFinanceEntries(userId: userId);
    final globalBudget = await BudgetService.getGlobalBudget(userId: userId);

    var assets = 0;
    var liabilities = 0;
    for (final e in entries.where((e) => !e.archived)) {
      if (e.kind == FinanceEntryKind.liability) {
        liabilities += e.amountCents;
      } else {
        assets += e.amountCents;
      }
    }

    var savings = 0;
    try {
      final goals = await GoalService.getGoals(userId: userId);
      for (final g in goals) {
        savings += g.savedCents;
      }
    } catch (_) {
      // Les objectifs restent optionnels : leur absence ne doit pas empêcher
      // l'affichage du patrimoine déclaratif.
    }

    return Finance360Snapshot(
      monthSummary: monthSummary,
      assetsCents: assets,
      liabilitiesCents: liabilities,
      netWorthCents: assets - liabilities,
      savingsGoalsCents: savings,
      globalBudget: globalBudget,
      entries: entries,
    );
  }

  /// Crée ou met à jour une entrée déclarative.
  static Future<void> save(FinanceEntry entry, {String userId = 'primary'}) async {
    final updated = await _db.updateFinanceEntry(entry, userId: userId);
    if (!updated) {
      await _db.insertFinanceEntry(entry, userId: userId);
    }
  }

  /// Archive sans supprimer : l'historique reste consultable.
  static Future<bool> archive(String id, {String userId = 'primary'}) {
    return _db.archiveFinanceEntry(id, userId: userId);
  }

  static Future<bool> restore(String id, {String userId = 'primary'}) {
    return _db.restoreFinanceEntry(id, userId: userId);
  }
}
