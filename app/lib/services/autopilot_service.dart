import 'package:shared_preferences/shared_preferences.dart';

import '../models/transaction.dart';
import 'database_service.dart';

/// Automatisations locales à règles explicites. Elles ne touchent jamais une
/// catégorie que la personne a choisie.
class AutopilotService {
  AutopilotService._();

  static String _key(String userId) => 'kalix_autopilot_categorize_$userId';

  static Future<bool> isEnabled({required String userId}) async =>
      (await SharedPreferences.getInstance()).getBool(_key(userId)) ?? false;

  static Future<void> setEnabled(bool value, {required String userId}) async =>
      (await SharedPreferences.getInstance()).setBool(_key(userId), value);

  /// Opérations non classées pour lesquelles une règle propose une catégorie.
  static Future<List<Transaction>> pending({required String userId}) async {
    final db = DatabaseService.instance;
    final rules = await db.buildRuleService(userId: userId);
    return [
      for (final t in await db.getTransactions(userId: userId))
        if (t.type != TransactionType.transfer)
          if (rules.apply(t) case final after when after.category != t.category)
            after,
    ];
  }

  /// Les range et renvoie leur nombre. L'ancienne catégorie reste dans
  /// l'historique de chaque opération.
  static Future<int> run({required String userId}) async {
    final changes = await pending(userId: userId);
    for (final t in changes) {
      await DatabaseService.instance.updateTransaction(t, userId: userId);
    }
    return changes.length;
  }

  static Future<void> runIfEnabled({required String userId}) async {
    if (await isEnabled(userId: userId)) await run(userId: userId);
  }
}
