import '../models/transaction.dart';

/// Méthode 50/30/20 : la moitié des revenus pour l'indispensable, 30 % pour
/// les envies, 20 % pour l'épargne. Un repère, pas une règle imposée.
const _needs = [
  'logement', 'loyer', 'aliment', 'courses', 'transport', 'santé', 'sante',
  'facture', 'assurance', 'énergie', 'energie', 'impôt', 'impot', 'crédit',
  'credit', 'éducation', 'education', 'enfant',
];

bool isNeed(String category) {
  final name = category.toLowerCase();
  return _needs.any(name.contains);
}

class Rule503020 {
  final int needsTarget, wantsTarget, savingsTarget;
  final int needsSpent, wantsSpent;
  const Rule503020(this.needsTarget, this.wantsTarget, this.savingsTarget,
      this.needsSpent, this.wantsSpent);
}

Rule503020 rule503020(
    int incomeCents, List<Transaction> transactions, DateTime month) {
  var needs = 0, wants = 0;
  for (final t in transactions) {
    if (t.isDeleted ||
        t.type != TransactionType.expense ||
        t.date.year != month.year ||
        t.date.month != month.month) {
      continue;
    }
    if (isNeed(t.category)) {
      needs += t.amountCents.abs();
    } else {
      wants += t.amountCents.abs();
    }
  }
  final needsTarget = incomeCents ~/ 2;
  final wantsTarget = incomeCents * 30 ~/ 100;
  return Rule503020(needsTarget, wantsTarget,
      incomeCents - needsTarget - wantsTarget, needs, wants);
}
