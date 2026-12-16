import 'database_service.dart';

class BudgetService {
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
