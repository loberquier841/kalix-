import '../models/money.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/transaction.dart';
import 'database_service.dart';

/// Plafonds semaine/année « bloquants » : réglage facultatif qui refuse la
/// saisie manuelle d'une dépense au-delà d'un plafond. Les imports et les
/// récurrences ne sont pas bloqués : ils décrivent des paiements déjà faits
/// ou déjà décidés.
class SpendingCapService {
  SpendingCapService._();

  static String _key(String userId) => 'spending_caps.blocking.$userId';

  static Future<bool> isEnabled({required String userId}) async =>
      (await SharedPreferences.getInstance()).getBool(_key(userId)) ?? false;

  static Future<void> setEnabled(bool enabled, {required String userId}) async {
    await (await SharedPreferences.getInstance()).setBool(_key(userId), enabled);
  }

  /// Message à afficher si [candidate] doit être refusée, `null` sinon.
  static Future<String?> check(
    Transaction candidate, {
    required String userId,
  }) async {
    if (candidate.type != TransactionType.expense) return null;
    if (!await isEnabled(userId: userId)) return null;

    final db = DatabaseService.instance;
    final budgets = (await db.getPeriodBudgets(userId: userId))
        .where((b) => b.category == candidate.category)
        .toList();
    if (budgets.isEmpty) return null;

    final all = await db.getTransactions(userId: userId);
    final others = all.where((t) => t.id != candidate.id).toList();
    for (final budget in budgets) {
      final before = budget.spentCents(all, candidate.date);
      final after = budget.spentCents([...others, candidate], candidate.date);
      // Une modification qui n'augmente pas la dépense reste toujours permise,
      // même si le plafond est déjà dépassé.
      if (after > budget.amountCents && after > before) {
        String euros(int cents) =>
            '${(cents / 100).toStringAsFixed(2).replaceAll('.', ',')} ${Money.symbol}';
        final left = budget.amountCents - budget.spentCents(others, candidate.date);
        return 'Plafond ${budget.category} ${budget.period.label} : il reste '
            '${euros(left < 0 ? 0 : left)}. Baisse le montant ou coupe le '
            'blocage dans Paramètres.';
      }
    }
    return null;
  }
}
