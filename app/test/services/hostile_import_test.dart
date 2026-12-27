import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/import_service.dart';
import 'package:kalix/services/statement_import_service.dart';
import 'package:kalix/services/xlsx_import_service.dart';

/// Fichiers abîmés ou piégés : un refus propre est permis, un plantage de type
/// (Error) ou un traitement sans fin ne l'est pas.
void main() {
  final rng = Random(42);
  String junk(int n) {
    const alphabet = 'abc012;,\t"\'\n\r<>/={}[]=+-@ éà€\u0000';
    return List.generate(n, (_) => alphabet[rng.nextInt(alphabet.length)])
        .join();
  }

  final samples = <String>[
    '',
    ';;;;;;',
    '"',
    'Date;Montant\n"31/02/2026;12',
    'Date;Libellé;Montant\n01/01/2026;=cmd|calc;-1e309\n',
    'Date;Montant\n01/01/2026;999999999999999999999999',
    '<OFX><STMTTRN><TRNAMT>abc<DTPOSTED>xx',
    '!Type:Bank\nDnimporte\nT-\n^\nD99/99/99\nT1\n^',
    '{"transactions": 12}',
    '[1,2,3]',
    for (var i = 0; i < 300; i++) junk(1 + rng.nextInt(400)),
  ];

  void survive(void Function() parse, String sample) {
    try {
      parse();
    } on Exception {
      // Refus attendu.
    } catch (e) {
      fail('${e.runtimeType} sur ${jsonEncode(sample)} : $e');
    }
  }

  test('CSV, JSON et relevés abîmés ne font jamais planter', () {
    for (final s in samples) {
      survive(() => ImportService.analyzeCsv(s), s);
      survive(() => ImportService.analyzeKalixJson(s), s);
      survive(() => StatementImportService.detectFormat(s), s);
      final format = StatementImportService.detectFormat(s);
      if (format != null) {
        survive(() => StatementImportService.parse(s), s);
      }
    }
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('un faux classeur Excel est refusé proprement', () {
    for (var i = 0; i < 100; i++) {
      final bytes = Uint8List.fromList(
          [0x50, 0x4b, 3, 4, ...List.generate(200, (_) => rng.nextInt(256))]);
      survive(() => XlsxImportService.listSheets(bytes), 'xlsx $i');
    }
  });
}
