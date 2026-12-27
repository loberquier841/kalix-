/// Ce que KALIX fait tout seul à partir de l'historique réel : des budgets par
/// catégorie et le résumé du mois écoulé. Rien n'est inventé : sans deux mois
/// d'opérations, rien n'est proposé.
library;

import 'package:shared_preferences/shared_preferences.dart';

import '../models/transaction.dart';
import 'database_service.dart';
import 'report_service.dart';

class AutoSetup {
  static String _budgetKey(String userId) => 'kalix_auto_budgets_$userId';
  static String _recapKey(String userId) => 'kalix_auto_recap_$userId';

  static bool _in(DateTime d, DateTime month) =>
      d.year == month.year && d.month == month.month;

  /// Une seule fois, et seulement si aucun budget par catégorie n'existe :
  /// la moyenne des derniers mois complets, arrondie à la dizaine d'euros.
  static Future<int> budgets({required String userId, DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_budgetKey(userId)) ?? false) return 0;
    final db = DatabaseService.instance;
    final existing = await db.getBudgets(userId: userId);
    if (existing.any((b) => b.category != null)) return 0;
    final today = now ?? DateTime.now();
    final expenses = [
      for (final t in await db.getTransactions(userId: userId))
        if (!t.isDeleted && t.type == TransactionType.expense) t
    ];
    final months = [
      for (var i = 1; i <= 3; i++) DateTime(today.year, today.month - i)
    ].where((m) => expenses.any((t) => _in(t.date, m))).toList();
    if (months.length < 2) return 0;
    final totals = <String, int>{};
    for (final t in expenses) {
      if (months.any((m) => _in(t.date, m))) {
        totals[t.category] = (totals[t.category] ?? 0) + t.amountCents.abs();
      }
    }
    var created = 0;
    for (final e in totals.entries) {
      if (e.key == 'Autre' || e.key == 'Non classée') continue;
      final cents = ((e.value / months.length) / 1000).ceil() * 1000;
      if (cents <= 0) continue;
      await db.insertBudget(
          BudgetEntry(
              id: 'auto_${userId}_${e.key}',
              category: e.key,
              amountCents: cents),
          userId: userId);
      created++;
    }
    await prefs.setBool(_budgetKey(userId), true);
    return created;
  }

  /// Le résumé du mois écoulé, une seule fois par mois ; `null` s'il n'y a
  /// rien à raconter ou s'il a déjà été montré.
  static Future<PeriodReport?> recap(
      {required String userId, DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    final today = now ?? DateTime.now();
    final month = DateTime(today.year, today.month - 1);
    final key = '${month.year}-${month.month}';
    if (prefs.getString(_recapKey(userId)) == key) return null;
    final all = [
      for (final t in await DatabaseService.instance
          .getTransactions(userId: userId))
        if (!t.isDeleted) t
    ];
    if (!all.any((t) => _in(t.date, month))) return null;
    final before = DateTime(month.year, month.month - 1);
    double sum(TransactionType type) => all
        .where((t) => t.type == type && _in(t.date, before))
        .fold(0.0, (s, t) => s + t.amountCents.abs() / 100);
    await prefs.setString(_recapKey(userId), key);
    return ReportService.build(
      month: month,
      transactions: all,
      previousExpenses: sum(TransactionType.expense),
      previousIncome: sum(TransactionType.income),
      comparedMonths: ReportService.countMonthsWithData(all),
    );
  }
}
