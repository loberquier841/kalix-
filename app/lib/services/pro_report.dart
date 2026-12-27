import '../models/csv_safe.dart';
import '../models/transaction.dart';

/// Aide de suivi pour les indépendants. Ce n'est pas un logiciel de
/// comptabilité certifié.
///
/// Une dépense compte quand elle porte l'étiquette « pro » ou « déductible ».
/// L'étiquette « tva:20 » indique que le montant contient 20 % de TVA.
class ProReport {
  final List<Transaction> lines;
  final Map<String, int> byCategory;
  final int totalCents;
  final int vatPaidCents;
  final int vatCollectedCents;
  const ProReport(this.lines, this.byCategory, this.totalCents,
      this.vatPaidCents, this.vatCollectedCents);
}

bool isPro(Transaction t) => t.tags.any((x) {
      final tag = x.trim().toLowerCase();
      return tag == 'pro' || tag == 'déductible' || tag == 'deductible';
    });

/// TVA contenue dans le montant TTC, d'après l'étiquette « tva:taux ».
int vatCents(Transaction t) {
  for (final x in t.tags) {
    final m = RegExp(r'^\s*tva\s*:\s*([0-9]+(?:[.,][0-9]+)?)\s*%?\s*$',
            caseSensitive: false)
        .firstMatch(x);
    final rate = double.tryParse(m?.group(1)?.replaceAll(',', '.') ?? '');
    if (rate != null && rate > 0 && rate < 100) {
      return (t.amountCents.abs() * rate / (100 + rate)).round();
    }
  }
  return 0;
}

ProReport proReport(List<Transaction> transactions, int year) {
  final lines = [
    for (final t in transactions)
      if (!t.isDeleted && t.date.year == year && isPro(t)) t
  ]..sort((a, b) => a.date.compareTo(b.date));
  final byCategory = <String, int>{};
  var total = 0, paid = 0, collected = 0;
  for (final t in lines) {
    if (t.type == TransactionType.expense) {
      total += t.amountCents.abs();
      byCategory[t.category] =
          (byCategory[t.category] ?? 0) + t.amountCents.abs();
      paid += vatCents(t);
    } else if (t.type == TransactionType.income) {
      collected += vatCents(t);
    }
  }
  return ProReport(lines, byCategory, total, paid, collected);
}

/// Export lisible par un tableur, pour le comptable.
String proCsv(ProReport report) {
  String cell(String v) => '"${csvSafe(v).replaceAll('"', '""')}"';
  String money(int cents) => (cents / 100).toStringAsFixed(2).replaceAll('.', ',');
  return [
    'Date;Type;Catégorie;Libellé;Montant TTC;TVA',
    for (final t in report.lines)
      [
        t.date.toIso8601String().substring(0, 10),
        t.type == TransactionType.expense ? 'Dépense' : 'Recette',
        cell(t.category),
        cell(t.description),
        money(t.amountCents.abs()),
        money(vatCents(t)),
      ].join(';'),
  ].join('\r\n');
}
