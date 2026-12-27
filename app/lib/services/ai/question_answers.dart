import '../../models/money.dart';
import '../../models/transaction.dart';
import '../../models/transaction_document.dart';

/// Questions précises sur les dépenses et les justificatifs. Les réponses
/// viennent uniquement des données reçues ; sans donnée, on le dit.
/// Renvoie null si la question n'est pas de ce genre.
String? answerDataQuestion({
  required String question,
  required List<Transaction> transactions,
  required List<TransactionDocument> documents,
  required DateTime now,
}) {
  final q = _plain(question);
  final period = _period(q, now);
  final live = [
    for (final t in transactions)
      if (!t.isDeleted) t
  ];
  if (RegExp(r'\b(factures?|justificatifs?|documents?|tickets?|recus?)\b')
      .hasMatch(q)) {
    return _documents(q, period, live, documents);
  }
  if (!RegExp(r'\b(combien|depense|paye)').hasMatch(q)) return null;
  final asked = RegExp(
          r'\b(?:en|au|aux|chez|pour les|pour le|pour la|dans les|dans le|dans la)\s+([a-z][a-z ]*)')
      .allMatches(q)
      .map((m) => _trimPeriod(m.group(1)!))
      .where((w) => w.isNotEmpty && !_months.containsKey(w))
      .firstOrNull;
  if (asked == null) return null;
  final wanted = _stem(asked);
  final (start, end, name) = period ?? _month(now.year, now.month, 'ce mois-ci');
  var cents = 0;
  var count = 0;
  String? label;
  for (final t in live) {
    if (t.date.isBefore(start) || !t.date.isBefore(end)) continue;
    final inCategory = _plain(t.category).contains(wanted);
    if (!inCategory && !_plain(t.description).contains(wanted)) continue;
    if (t.type == TransactionType.expense) {
      cents += t.amountCents.abs();
      count++;
      label ??= inCategory ? t.category : null;
    } else if (t.type == TransactionType.refund) {
      cents -= t.amountCents.abs();
    }
  }
  if (count == 0) {
    return 'Je ne trouve aucune dépense « $asked » $name. '
        'Je préfère ne pas donner de chiffre au hasard.';
  }
  return 'Tu as dépensé ${_euros(cents)} en ${label ?? asked} $name '
      '($count opération${count > 1 ? 's' : ''}, remboursements déduits).';
}

String _documents(String q, (DateTime, DateTime, String)? period,
    List<Transaction> transactions, List<TransactionDocument> documents) {
  final byId = {for (final t in transactions) t.id: t};
  final subject = RegExp(
          r'(?:factures?|justificatifs?|documents?|tickets?|recus?)\s+(?:de l|d|de la|du|des|de)\s*([a-z]+)')
      .firstMatch(q)
      ?.group(1);
  final wanted =
      subject == null || _months.containsKey(subject) ? null : _stem(subject);
  final found = <(DateTime, TransactionDocument, Transaction?)>[];
  for (final d in documents) {
    if (d.isDeleted) continue;
    final t = byId[d.transactionId];
    final date = t?.date ?? DateTime.tryParse(d.createdAt)?.toLocal();
    if (date == null) continue;
    if (period != null &&
        (date.isBefore(period.$1) || !date.isBefore(period.$2))) {
      continue;
    }
    if (wanted != null &&
        !_plain('${d.fileName} ${d.category ?? ''} ${d.note ?? ''} '
                '${t?.description ?? ''} ${t?.category ?? ''}')
            .contains(wanted)) {
      continue;
    }
    found.add((date, d, t));
  }
  final suffix = [
    if (wanted != null) ' pour « $subject »',
    if (period != null) ' ${period.$3}',
  ].join();
  // « Quand ai-je payé… » : la réponse peut venir d'une opération sans pièce.
  if (q.startsWith('quand') && wanted != null) {
    final paid = [
      for (final t in transactions)
        if (t.type == TransactionType.expense &&
            (period == null ||
                (!t.date.isBefore(period.$1) && t.date.isBefore(period.$2))) &&
            _plain('${t.description} ${t.category}').contains(wanted))
          t
    ]..sort((a, b) => b.date.compareTo(a.date));
    if (paid.isEmpty) return 'Je ne trouve aucun paiement$suffix.';
    final t = paid.first;
    return 'Dernier paiement$suffix : le ${_date(t.date)}, '
        '${_euros(t.amountCents.abs())} (${t.description}).';
  }
  if (found.isEmpty) return 'Aucun justificatif enregistré$suffix.';
  found.sort((a, b) => a.$1.compareTo(b.$1));
  return [
    '${found.length} justificatif${found.length > 1 ? 's' : ''}$suffix :',
    for (final f in found)
      '- ${_date(f.$1)} : ${f.$2.fileName}'
          '${f.$3 == null ? '' : ' (${_euros(f.$3!.amountCents.abs())})'}',
  ].join('\n');
}

const _months = {
  'janvier': 1, 'fevrier': 2, 'mars': 3, 'avril': 4, 'mai': 5, 'juin': 6,
  'juillet': 7, 'aout': 8, 'septembre': 9, 'octobre': 10, 'novembre': 11,
  'decembre': 12,
};

(DateTime, DateTime, String) _month(int year, int month, String name) =>
    (DateTime(year, month), DateTime(year, month + 1), name);

(DateTime, DateTime, String)? _period(String q, DateTime now) {
  if (q.contains('mois dernier') || q.contains('mois passe')) {
    return _month(now.year, now.month - 1, 'le mois dernier');
  }
  if (q.contains('ce mois')) return _month(now.year, now.month, 'ce mois-ci');
  if (q.contains('cette annee')) {
    return (DateTime(now.year), DateTime(now.year + 1), 'cette année');
  }
  for (final e in _months.entries) {
    if (RegExp('\\b${e.key}\\b').hasMatch(q)) {
      // Un mois pas encore commencé cette année désigne l'an passé.
      final year = e.value > now.month ? now.year - 1 : now.year;
      return _month(year, e.value, 'en ${e.key} $year');
    }
  }
  return null;
}

String _trimPeriod(String words) => words
    .split(RegExp(r'\b(ce|cette|le mois|depuis|sur|pendant|en)\b'))
    .first
    .trim();

/// « restau », « restaurants » et « Restaurant » doivent se retrouver.
String _stem(String word) {
  var w = word.trim();
  if (w.startsWith('resto') || w.startsWith('restau')) return 'restau';
  if (w.length > 3 && (w.endsWith('s') || w.endsWith('x'))) {
    w = w.substring(0, w.length - 1);
  }
  return w;
}

String _plain(String s) {
  const from = 'àâäéèêëîïôöùûüç’';
  const to = "aaaeeeeiioouuuc'";
  var out = s.toLowerCase();
  for (var i = 0; i < from.length; i++) {
    out = out.replaceAll(from[i], to[i]);
  }
  return out.replaceAll(RegExp(r"[^a-z0-9]+"), ' ').trim();
}

String _euros(int cents) =>
    Money.fromCents(cents).format(symbol: true, group: true);

String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
