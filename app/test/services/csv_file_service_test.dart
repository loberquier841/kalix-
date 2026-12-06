import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/csv_file_service.dart';

void main() {
  group('CsvFileService.decodeCsvBytes', () {
    test('décode l’UTF-8 et retire le BOM', () {
      final bytes = <int>[
        0xEF,
        0xBB,
        0xBF,
        ...utf8.encode('date;libellé\n2026-01-01;Café'),
      ];

      final text = CsvFileService.decodeCsvBytes(bytes);

      expect(text.startsWith('date;'), isTrue);
      expect(text.contains('libellé'), isTrue);
    });

    test('décode un export Windows-1252 avec accents', () {
      // "Catégorie" en Windows-1252 : é = 0xE9, invalide en UTF-8.
      final bytes = <int>[
        ...ascii.encode('Cat'),
        0xE9,
        ...ascii.encode('gorie;montant'),
      ];

      final text = CsvFileService.decodeCsvBytes(bytes);

      expect(text, 'Catégorie;montant');
    });

    test('renvoie une chaîne vide pour un fichier vide', () {
      expect(CsvFileService.decodeCsvBytes(const <int>[]), '');
    });
  });

  group('CsvFileService.suggestedFileName', () {
    test('produit un nom horodaté stable', () {
      final name = CsvFileService.suggestedFileName(
        DateTime(2026, 3, 7, 9, 5),
      );

      expect(name, 'tena_transactions_20260307_0905.csv');
    });
  });
}
