import '../models/transaction.dart';

/// Reste non remboursé d'une dépense, ou `null` si aucun remboursement.
int? remainingAfterRefunds(Transaction expense, Iterable<Transaction> all) {
  if (expense.type != TransactionType.expense) return null;
  var refunded = 0;
  var found = false;
  for (final t in all) {
    if (t.type == TransactionType.refund &&
        t.refundOf == expense.id &&
        !t.isDeleted) {
      refunded += t.amountCents.abs();
      found = true;
    }
  }
  return found ? expense.amountCents.abs() - refunded : null;
}

/// Sépare [source] en deux opérations dont la somme reste le montant initial.
/// La première garde l'identifiant (justificatifs et liens conservés).
(Transaction, Transaction)? splitTransaction(
  Transaction source, {
  required int partCents,
  required String partCategory,
  required String newId,
}) {
  final total = source.amountCents.abs();
  if (partCents <= 0 || partCents >= total) return null;
  final sign = source.amountCents < 0 ? -1 : 1;
  return (
    source.copyWith(amountCents: sign * (total - partCents)),
    Transaction(
      id: newId,
      amountCents: sign * partCents,
      category: partCategory,
      description: source.description,
      date: source.date,
      type: source.type,
      accountId: source.accountId,
      transferAccountId: source.transferAccountId,
      notes: source.notes,
      tags: source.tags,
    ),
  );
}

/// Doublons probables de [kept] : même compte, même sens, même montant, à trois
/// jours près.
List<Transaction> probableDuplicates(
        Transaction kept, Iterable<Transaction> all) =>
    [
      for (final t in all)
        if (t.id != kept.id &&
            !t.isDeleted &&
            t.type == kept.type &&
            t.accountId == kept.accountId &&
            t.transferAccountId == kept.transferAccountId &&
            t.amountCents.abs() == kept.amountCents.abs() &&
            t.date.difference(kept.date).inHours.abs() <= 72)
          t,
    ];

/// Reprend sur [kept] les notes et étiquettes de [other].
Transaction mergedTransaction(Transaction kept, Transaction other) =>
    kept.copyWith(
      notes: [kept.notes, if (other.notes != kept.notes) other.notes]
          .where((n) => n.isNotEmpty)
          .join(' · '),
      tags: {...kept.tags, ...other.tags}.toList(),
    );
