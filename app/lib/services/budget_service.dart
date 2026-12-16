import '../models/transaction.dart';
import 'database_service.dart';

class BudgetService {
  /// Montant mensuel proposé pour [category] : moyenne des dépenses des trois
  /// mois complets précédant [now], arrondie à la dizaine supérieure. Seuls
  /// les mois où la catégorie a été utilisée comptent ; `null` sans historique.
  static double? suggestMonthlyBudget(
    Iterable<Transaction> transactions,
    String category,
    DateTime now,
  ) {
    final from = DateTime(now.year, now.month - 3);
    final until = DateTime(now.year, now.month);
    final centsByMonth = <int, int>{};
    for (final t in transactions) {
      if (t.isDeleted ||
          t.type != TransactionType.expense ||
          t.category != category ||
          t.date.isBefore(from) ||
          !t.date.isBefore(until)) {
        continue;
      }
      centsByMonth[t.date.month] =
          (centsByMonth[t.date.month] ?? 0) + t.amountCents.abs();
    }
    if (centsByMonth.isEmpty) return null;
    final averageCents =
        centsByMonth.values.reduce((a, b) => a + b) / centsByMonth.length;
    return (averageCents / 1000).ceil() * 10.0;
  }

  static final DatabaseService _db = DatabaseService.instance;

  static Future<double> getGlobalBudget({String userId = 'primary'}) async {
    return _db.getGlobalBudget(userId: userId);
  }

  static Future<void> setGlobalBudget(double amount, {String userId = 'primary'}) async {
    await _db.setGlobalBudget(amount, userId: userId);
  }

  static Future<double> getCategoryBudget(String category, {String userId = 'primary'}) async {
    return _db.getCategoryBudget(category, userId: userId);
  }

  static Future<void> setCategoryBudget(String category, double amount, {String userId = 'primary'}) async {
    await _db.setCategoryBudget(category, amount, userId: userId);
  }

  static Future<void> deleteCategoryBudget(String category, {String userId = 'primary'}) async {
    await _db.deleteCategoryBudget(category, userId: userId);
  }

  /// Si le report du solde non dépensé est activé pour cette catégorie
  /// (KALIX-F07551–07600).
  static Future<bool> getCategoryBudgetCarryOverEnabled(String category, {String userId = 'primary'}) {
    return _db.getCategoryBudgetCarryOverEnabled(category, userId: userId);
  }

  static Future<void> setCategoryBudgetCarryOver(String category, bool enabled, {String userId = 'primary'}) {
    return _db.setCategoryBudgetCarryOver(category, enabled, userId: userId);
  }

  /// Budget réellement disponible pour [category] en [month] : le montant
  /// réglé, augmenté du solde non dépensé des mois précédents si le report
  /// est activé. Sans report, identique à [getCategoryBudget].
  static Future<double> getEffectiveCategoryBudget(String category, DateTime month, {String userId = 'primary'}) {
    return _db.getEffectiveCategoryBudget(category, month, userId: userId);
  }
}
