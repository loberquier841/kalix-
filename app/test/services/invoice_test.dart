import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/invoice_reader.dart';
import 'package:kalix/widgets/invoice_import.dart';

Uint8List pdf(String content, {bool compressed = false}) {
  final body = compressed
      ? latin1.decode(const ZLibEncoder().encode(latin1.encode(content)))
      : content;
  return Uint8List.fromList(latin1
      .encode('%PDF-1.4\n1 0 obj\n<<>>\nstream\n$body\nendstream\nendobj\n'));
}

const page = 'BT (EDF Particuliers) Tj 0 -14 Td (Facture du 12/01/2026) Tj '
    '0 -14 Td (Abonnement 12,00 \\200) Tj T* (Total TTC ) Tj [(84,) 20 (50 \\200)] TJ ET';

void main() {
  test('montant, date et émetteur, flux compressé ou non', () {
    for (final compressed in [false, true]) {
      final invoice = readInvoice(pdf(page, compressed: compressed));
      expect(invoice.cents, 8450);
      expect(invoice.date, DateTime(2026, 1, 12));
      expect(invoice.issuer, 'EDF Particuliers');
    }
  });

  test('un scan sans texte ne donne aucun chiffre', () {
    final invoice = readInvoice(pdf('q 100 0 0 100 0 0 cm /Im1 Do Q'));
    expect(invoice.readable, isFalse);
  });

  test('propose seulement l’opération du même montant et proche', () {
    Transaction t(String id, int cents, DateTime date) => Transaction(
        id: id,
        amountCents: cents,
        category: 'Énergie',
        description: '',
        date: date,
        type: TransactionType.expense);
    expect(
        invoiceMatches(readInvoice(pdf(page)), [
          t('bon', 8450, DateTime(2026, 1, 15)),
          t('loin', 8450, DateTime(2026, 3, 1)),
          t('autre', 8400, DateTime(2026, 1, 15)),
        ]).map((x) => x.id),
        ['bon']);
  });
}
