import '../models/category.dart';
import '../models/transaction.dart';
import 'banking/bank_label.dart';
import 'database_service.dart';
import 'transaction_rule_service.dart';

/// Nombre de classements identiques avant d'en faire une règle.
const int learningThreshold = 3;

/// Mot qui identifie le commerçant d'un libellé.
String? merchantKey(String description) {
  final brand = merchantName(description);
  if (brand != null) return brand.toLowerCase();
  final words = description
      .toLowerCase()
      .split(RegExp(r'[^a-zà-ÿ]+'))
      .where((w) =>
          w.length > 3 &&
          !const {'carte', 'virement', 'paiement', 'prlv', 'achat'}
              .contains(w));
  return words.isEmpty ? null : words.first;
}

/// Après une correction de catégorie : si le même commerçant a été rangé trois
/// fois au même endroit, retient la règle. Elle reste visible et supprimable
/// dans les règles de catégorie.
Future<bool> learnFromCorrection(Transaction corrected,
    {String userId = 'primary'}) async {
  final key = merchantKey(corrected.description);
  if (key == null) return false;
  final db = DatabaseService.instance;
  final rules = await db.getCategoryRules(userId: userId);
  if (rules.any((r) =>
      r.category == corrected.category && r.keywords.contains(key))) {
    return false;
  }
  final same = (await db.getTransactions(userId: userId))
      .where((t) =>
          t.category == corrected.category &&
          merchantKey(t.description) == key)
      .length;
  if (same < learningThreshold) return false;
  await db.insertCategoryRule(
      TransactionRule(
          keywords: [key],
          category: corrected.category,
          priority: 100,
          userDefined: true),
      userId: userId);
  return true;
}

/// Nom de sous-catégorie vers nom de sa catégorie parente.
Map<String, String> parentNames(Iterable<Category> categories) {
  final byId = {for (final c in categories) c.id: c.name};
  return {
    for (final c in categories)
      if (c.parentId != null && byId[c.parentId] != null)
        c.name: byId[c.parentId]!,
  };
}
