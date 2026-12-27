/// Lecture d'une facture PDF sur l'appareil, sans reconnaissance d'image.
///
/// Ne lit que le texte réel d'un PDF à polices simples. Une photo, un scan ou
/// une police codée ne donnent rien : la personne saisit alors elle-même.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

class Invoice {
  final int? cents;
  final DateTime? date;
  final String? issuer;
  const Invoice({this.cents, this.date, this.issuer});
  bool get readable => cents != null || date != null;
}

/// Au-delà, une facture n'en est plus une : évite de gonfler la mémoire.
const _maxBytes = 8 * 1024 * 1024;

String pdfText(Uint8List bytes) {
  if (bytes.length > _maxBytes) return '';
  final raw = latin1.decode(bytes);
  final out = StringBuffer();
  final streams =
      RegExp(r'stream\r?\n(.*?)\r?\n?endstream', dotAll: true).allMatches(raw);
  final token = RegExp(
      r'\((?:\\.|[^\\()])*\)|\bT[jJdDm*]\b|\bET\b|\bT\*', dotAll: true);
  for (final m in streams.take(200)) {
    var content = m.group(1)!;
    try {
      final inflated = const ZLibDecoder().decodeBytes(latin1.encode(content));
      if (inflated.length > _maxBytes) continue;
      if (inflated.isNotEmpty) content = latin1.decode(inflated);
    } catch (_) {
      // Flux non compressé, ou image : lu tel quel.
    }
    if (!content.contains('BT')) continue;
    for (final t in token.allMatches(content)) {
      final s = t.group(0)!;
      if (s.startsWith('(')) {
        out.write(s
            .substring(1, s.length - 1)
            .replaceAllMapped(RegExp(r'\\([0-7]{1,3})'),
                (m) => String.fromCharCode(int.parse(m[1]!, radix: 8)))
            .replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1]!));
      } else if (s != 'Tj' && s != 'TJ') {
        out.write('\n');
      }
    }
    out.write('\n');
  }
  return out.toString().replaceAll('\u0080', '€');
}

const _months = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août',
  'septembre', 'octobre', 'novembre', 'décembre',
];

Invoice readInvoiceText(String text) {
  final lines = [
    for (final l in text.split('\n'))
      if (l.trim().isNotEmpty) l.trim()
  ];
  final amount = RegExp(r'(\d{1,3}(?:[  .]\d{3})+|\d+)[,.](\d{2})(?!\d|[./-]\d)');
  int? cents;
  int value(RegExpMatch m) =>
      int.parse(m[1]!.replaceAll(RegExp(r'[  .]'), '')) * 100 +
      int.parse(m[2]!);
  // La ligne « à payer » ou « TTC » l'emporte ; sinon le plus gros montant en €.
  for (final key in ['à payer', 'net à payer', 'total ttc', 'montant ttc',
    'total']) {
    for (var i = 0; i < lines.length && cents == null; i++) {
      if (!lines[i].toLowerCase().contains(key)) continue;
      final here = amount.allMatches(lines[i]).toList();
      final next = i + 1 < lines.length
          ? amount.allMatches(lines[i + 1]).toList()
          : const <RegExpMatch>[];
      final found = here.isNotEmpty ? here : next;
      if (found.isNotEmpty) cents = value(found.last);
    }
    if (cents != null) break;
  }
  if (cents == null) {
    for (final l in lines.where((l) => l.contains('€'))) {
      for (final m in amount.allMatches(l)) {
        if (cents == null || value(m) > cents) cents = value(m);
      }
    }
  }

  DateTime? check(int y, int m, int d) {
    final date = DateTime(y, m, d);
    return date.month == m && date.day == d && y > 2000 && y < 2100
        ? date
        : null;
  }

  DateTime? date;
  final digits = RegExp(r'\b(\d{1,2})[/.-](\d{1,2})[/.-](\d{4})\b');
  final words = RegExp('\\b(\\d{1,2})(?:er)? (${_months.join('|')}) (\\d{4})\\b',
      caseSensitive: false);
  for (final l in lines) {
    final n = digits.firstMatch(l);
    final w = words.firstMatch(l);
    if (n != null) {
      date = check(int.parse(n[3]!), int.parse(n[2]!), int.parse(n[1]!));
    } else if (w != null) {
      date = check(int.parse(w[3]!),
          _months.indexOf(w[2]!.toLowerCase()) + 1, int.parse(w[1]!));
    }
    if (date != null) break;
  }

  final issuer = lines
      .where((l) =>
          RegExp(r'[A-Za-zÀ-ÿ]{3}').hasMatch(l) &&
          !l.toLowerCase().startsWith('facture'))
      .firstOrNull;
  return Invoice(cents: cents, date: date, issuer: issuer);
}

Invoice readInvoice(Uint8List bytes) => readInvoiceText(pdfText(bytes));
