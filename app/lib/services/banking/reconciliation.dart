import '../../models/banking/bank_transaction.dart';
import '../../models/transaction.dart';
import 'bank_label.dart';

/// Saisie manuelle qui correspond vraisemblablement à une ligne de la banque :
/// même montant, à trois jours près. Proposée, jamais fusionnée d'office.
Transaction? matchingEntry(
  BankTransaction bank,
  Iterable<Transaction> entries, {
  Set<String> alreadyLinked = const {},
}) {
  final brand = merchantName(bank.label);
  Transaction? best;
  var bestScore = -1;
  for (final t in entries) {
    if (t.isDeleted ||
        alreadyLinked.contains(t.id) ||
        t.amountCents.abs() != bank.absoluteAmountCents ||
        (t.type == TransactionType.expense) != bank.isExpense) {
      continue;
    }
    final days = DateTime(t.date.year, t.date.month, t.date.day)
        .difference(DateTime(bank.transactionDate.year,
            bank.transactionDate.month, bank.transactionDate.day))
        .inDays
        .abs();
    if (days > 3) continue;
    final sameWords = _words(t.description).intersection(_words(bank.label));
    final sameBrand = brand != null && merchantName(t.description) == brand;
    // Sans mot commun, seule une date identique est assez sûre.
    if (sameWords.isEmpty && !sameBrand && days > 0) continue;
    final score = (sameBrand ? 10 : 0) + sameWords.length * 2 + (3 - days);
    if (score > bestScore) {
      best = t;
      bestScore = score;
    }
  }
  return best;
}

Set<String> _words(String s) => s
    .toLowerCase()
    .split(RegExp(r'[^a-zà-ÿ0-9]+'))
    .where((w) => w.length > 3)
    .toSet();
