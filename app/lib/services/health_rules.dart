import '../models/recurring_transaction.dart';
import '../models/transaction.dart';
import 'banking/bank_label.dart';
import 'transaction_rule_service.dart';

/// Règles du Jour 13 : tout est calculé sur l'appareil, sans e-mail ni réseau.

/// Étiquette à poser sur une dépense dont on attend le remboursement.
const String expectedRefundTag = 'remboursement attendu';

/// Délai au-delà duquel un remboursement attendu est signalé absent.
const int refundWaitDays = 30;

/// Projection du solde jusqu'à la fin du mois avec les seules opérations
/// récurrentes connues. C'est une estimation, pas une promesse.
class MonthOutlook {
  final int endBalanceCents;

  /// Premier jour où le solde passerait sous zéro, ou null.
  final DateTime? overdraftOn;

  /// Prélèvements et dépenses récurrentes encore à venir ce mois-ci.
  final int upcomingCents;

  /// Somme dépensable sans toucher à ce qui est prévu.
  final int safeCents;
  final int savingsCents;
  final int marginCents;
  const MonthOutlook({
    required this.endBalanceCents,
    required this.overdraftOn,
    required this.upcomingCents,
    required this.safeCents,
    required this.savingsCents,
    required this.marginCents,
  });
}

MonthOutlook monthOutlook({
  required int availableCents,
  required List<RecurringTransaction> rules,
  required int monthlySavingsCents,
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final end = DateTime(now.year, now.month + 1, 0);
  final events = <(DateTime, int)>[];
  for (final r in rules) {
    if (!r.isActive || r.isDeleted || r.type == TransactionType.transfer) {
      continue;
    }
    final sign = r.type == TransactionType.expense ? -1 : 1;
    var next = r.nextGenerationDate.toLocal();
    for (var i = 0; i < 40; i++) {
      final day = DateTime(next.year, next.month, next.day);
      if (day.isAfter(end)) break;
      if (r.endDate != null && day.isAfter(r.endDate!)) break;
      if (!day.isBefore(today)) {
        events.add((day, sign * r.amountCents.abs()));
      }
      next = r.calculateNextGenerationDate(fromDate: next);
    }
  }
  // Le même jour, on compte les sorties avant les entrées (cas défavorable).
  events.sort((a, b) {
    final d = a.$1.compareTo(b.$1);
    return d != 0 ? d : a.$2.compareTo(b.$2);
  });
  var balance = availableCents;
  var upcoming = 0;
  DateTime? overdraft = balance < 0 ? today : null;
  for (final e in events) {
    balance += e.$2;
    if (e.$2 < 0) upcoming -= e.$2;
    if (balance < 0) overdraft ??= e.$1;
  }
  // Marge de précaution : un dixième de ce qui reste, les revenus à venir
  // n'étant pas comptés tant qu'ils ne sont pas arrivés.
  final rest = availableCents - upcoming - monthlySavingsCents;
  final margin = rest > 0 ? rest ~/ 10 : 0;
  return MonthOutlook(
    endBalanceCents: balance,
    overdraftOn: overdraft,
    upcomingCents: upcoming,
    safeCents: rest > 0 ? rest - margin : 0,
    savingsCents: monthlySavingsCents,
    marginCents: margin,
  );
}

/// Un abonnement payé chaque mois au même prix depuis six mois.
class OldSubscription {
  final String name;
  final int amountCents;
  final int months;
  const OldSubscription(this.name, this.amountCents, this.months);
}

/// « Probablement oublié » : l'application ne voit pas si le service est
/// utilisé, seulement que rien n'a bougé. La personne juge.
List<OldSubscription> forgottenSubscriptions({
  required List<Transaction> transactions,
  required DateTime now,
}) {
  const skipped = {'Logement', 'Loyer', 'Impôts', 'Assurance', 'Épargne'};
  final byMerchant = <String, List<Transaction>>{};
  for (final t in transactions) {
    if (t.isDeleted || t.type != TransactionType.expense) continue;
    if (skipped.contains(t.category)) continue;
    final key = TransactionRuleService.normalizeMerchant(t.description);
    if (key.isEmpty) continue;
    byMerchant.putIfAbsent(key, () => []).add(t);
  }
  final month = now.year * 12 + now.month;
  int monthOf(Transaction t) => t.date.year * 12 + t.date.month;
  final out = <OldSubscription>[];
  for (final list in byMerchant.values) {
    list.sort((a, b) => a.date.compareTo(b.date));
    final amount = list.last.amountCents.abs();
    // Toujours en cours : prélevé ce mois-ci ou le précédent.
    var cursor = monthOf(list.last);
    if (cursor < month - 1) continue;
    var months = 0;
    while (true) {
      final inMonth = list.where((t) => monthOf(t) == cursor).toList();
      if (inMonth.length != 1 || inMonth.first.amountCents.abs() != amount) {
        break;
      }
      months++;
      cursor--;
    }
    // Au-delà de 100 € par mois ce n'est pas un abonnement qu'on oublie.
    if (months >= 6 && amount <= 10000) {
      out.add(OldSubscription(list.last.description, amount, months));
    }
  }
  out.sort((a, b) => b.amountCents.compareTo(a.amountCents));
  return out;
}

/// Frais et agios débités ces [days] derniers jours.
List<Transaction> recentBankFees({
  required List<Transaction> transactions,
  required DateTime now,
  int days = 7,
}) {
  final since = now.subtract(Duration(days: days));
  return [
    for (final t in transactions)
      if (!t.isDeleted &&
          t.type == TransactionType.expense &&
          !t.date.isBefore(since) &&
          !t.date.isAfter(now) &&
          (t.category == bankFeesCategory ||
              suggestBankCategory(t.description, -t.amountCents.abs()) ==
                  bankFeesCategory))
        t
  ];
}

enum RefundState { waiting, received, missing }

/// Suit les dépenses étiquetées [expectedRefundTag]. Un même encaissement ne
/// sert qu'à une seule dépense.
List<({Transaction expense, RefundState state})> expectedRefunds({
  required List<Transaction> transactions,
  required DateTime now,
}) {
  final used = <String>{};
  final waiting = [
    for (final t in transactions)
      if (!t.isDeleted &&
          t.type == TransactionType.expense &&
          t.tags.any((x) => x.trim().toLowerCase() == expectedRefundTag))
        t
  ]..sort((a, b) => a.date.compareTo(b.date));
  final credits = [
    for (final t in transactions)
      if (!t.isDeleted &&
          (t.type == TransactionType.refund || t.type == TransactionType.income))
        t
  ]..sort((a, b) => a.date.compareTo(b.date));
  return [
    for (final e in waiting)
      () {
        for (final c in credits) {
          if (used.contains(c.id) || c.date.isBefore(e.date)) continue;
          if (c.refundOf == e.id ||
              (c.refundOf == null &&
                  c.amountCents.abs() == e.amountCents.abs())) {
            used.add(c.id);
            return (expense: e, state: RefundState.received);
          }
        }
        final late = now.difference(e.date).inDays > refundWaitDays;
        return (
          expense: e,
          state: late ? RefundState.missing : RefundState.waiting
        );
      }()
  ];
}
