/// Lecture locale et déterministe d'un classeur XLSX.
///
/// KALIX ne fait pas confiance à une bibliothèque « magique » pour décider du
/// sens des colonnes : le classeur est converti enun CSV brut, puis le pipeline
/// d'import habituel détecte le séparateur, l'en-tête et le mapping. La ou les
/// feuilles sont toujours affichées à la personne avant import, et une feuille
/// doit être choisie explicitement lorsqu'il y en a plusieurs.
///
/// Aucun octet ne quitte l'appareil. Les montants ne sont pas arrondis ici :
/// la conversion texte conserve la valeur telle qu'elle figure dans la cellule.
library;

import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:csv/csv.dart';
import 'package:xml/xml.dart';

/// Feuille réellement présente dans le classeur.
class XlsxSheet {
  final String name;
  final String path;

  const XlsxSheet({required this.name, required this.path});

  @override
  String toString() => '$name ($path)';
}

/// Exception levée lorsqu'un classeur est illisible ou non pris en charge.
class XlsxImportException implements Exception {
  final String message;

  const XlsxImportException(this.message);

  @override
  String toString() => message;
}

class XlsxImportService {
  const XlsxImportService._();

  /// Taille décompressée maximale acceptée (protection contre les archives
  /// bombes). Au-delà, on refuse instead of de charger silencieusement la
  /// mémoire.
  static const int maxUncompressedBytes = 100 * 1024 * 1024;

  static XmlDocument _document(List<int> bytes, String label) {
    try {
      return XmlDocument.parse(utf8.decode(bytes, allowMalformed: true));
    } catch (error) {
      throw XlsxImportException('$label illisible : $error');
    }
  }

  static String _attr(XmlElement element, String localName) {
    for (final attribute in element.attributes) {
      if (attribute.localName == localName) return attribute.value;
    }
    return '';
  }

  /// Liste les feuilles dans l'ordre déclaré par le classeur.
  static List<XlsxSheet> listSheets(List<int> bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    _checkSize(archive);

    final rels = <String, String>{};
    final relsFile = archive.findFile('xl/_rels/workbook.xml.rels');
    if (relsFile != null) {
      final relDoc = _document(relsFile.content as List<int>, 'Relations du classeur');
      for (final rel in relDoc.findAllElements('Relationship')) {
        final id = _attr(rel, 'Id');
        var target = _attr(rel, 'Target').replaceAll('\\', '/');
        if (target.isNotEmpty) {
          if (target.startsWith('/')) {
            target = target.substring(1);
          } else if (!target.startsWith('xl/')) {
            target = 'xl/$target';
          }
          rels[id] = target;
        }
      }
    }

    final workbook = archive.findFile('xl/workbook.xml');
    if (workbook != null) {
      final doc = _document(workbook.content as List<int>, 'Structure du classeur');
      final sheets = <XlsxSheet>[];
      for (final element in doc.findAllElements('sheet')) {
        final name = _attr(element, 'name').trim();
        final id = _attr(element, 'id');
        final path = rels[id];
        if (name.isNotEmpty && path != null && archive.findFile(path) != null) {
          sheets.add(XlsxSheet(name: name, path: path));
        }
      }
      if (sheets.isNotEmpty) return sheets;
    }

    // Repli honnête lorsque les relations sont absentes : on expose les noms
    // de fichiers internes plutôt que de prétendre connaître le libellé.
    return archive.files
        .where(
          (file) =>
              file.name.startsWith('xl/worksheets/') &&
              file.name.endsWith('.xml'),
        )
        .map((file) => XlsxSheet(name: file.name.split('/').last, path: file.name))
        .toList();
  }

  static void _checkSize(Archive archive) {
    final total = archive.files.fold<int>(
      0,
      (sum, file) => sum + file.size,
    );
    if (total > maxUncompressedBytes) {
      throw const XlsxImportException(
        'Classeur trop volumineux après décompression (limite : 100 Mo).',
      );
    }
  }

  static String _nodeText(XmlNode node) {
    final buffer = StringBuffer();
    void visit(XmlNode current) {
      if (current is XmlText) {
        buffer.write(current.value);
        return;
      }
      for (final child in current.children) {
        visit(child);
      }
    }

    visit(node);
    return buffer.toString();
  }

  static List<String> _sharedStrings(Archive archive) {
    final file = archive.findFile('xl/sharedStrings.xml');
    if (file == null) return const <String>[];

    final doc = _document(file.content as List<int>, 'Chaînes partagées');
    return doc
        .findAllElements('si')
        .map(_nodeText)
        .toList(growable: false);
  }

  static int _columnIndex(String reference, int fallback) {
    if (reference.isEmpty) return fallback;
    final letters = reference.replaceAll(RegExp(r'[0-9$]'), '').toUpperCase();
    if (letters.isEmpty) return fallback;

    var index = 0;
    for (final codeUnit in letters.codeUnits) {
      if (codeUnit < 65 || codeUnit > 90) return fallback;
      index = index * 26 + (codeUnit - 64);
    }
    return index - 1;
  }

  static String _cellValue(
    XmlElement cell,
    List<String> sharedStrings,
    bool date1904,
    bool isDateColumn,
  ) {
    final rawType = _attr(cell, 't');
    final type = rawType.toLowerCase();

    if (type == 'inlinestr') {
      final inline = cell.findElements('is');
      return inline.isEmpty ? '' : _nodeText(inline.first);
    }

    final values = cell.findElements('v');
    if (values.isEmpty) return '';
    final value = _nodeText(values.first).trim();
    if (value.isEmpty) return '';

    if (type == 's') {
      final index = int.tryParse(value);
      if (index == null || index < 0 || index >= sharedStrings.length) {
        throw const XlsxImportException(
          'Référence de chaîne partagée invalide dans le classeur.',
        );
      }
      return sharedStrings[index];
    }

    if (type == 'b') return value == '1' ? 'VRAI' : 'FAUX';
    if (type == 'e' || type == 'str') return value;

    // Les dates XLSX sont des numéros de série. On ne les convertit que dans
    // une colonne explicitement intitulée « date », et dans une plage
    // plausible, pour ne jamais transformer un montant en date par erreur.
    if (isDateColumn) {
      final serial = double.tryParse(value);
      if (serial != null && serial > 100 && serial < 100000) {
        final epoch = date1904
            ? DateTime.utc(1904, 1, 1)
            : DateTime.utc(1899, 12, 30);
        final date = epoch.add(Duration(days: serial.round()));
        return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
            '${date.day.toString().padLeft(2, '0')}';
      }
    }

    return value;
  }

  /// Convertit la feuille demandée en texte CSV (séparateur virgule).
  ///
  /// Si [sheetPath] est omis et que le classeur contient plusieurs feuilles,
  /// la première est utilisée mais [XlsxSheet.name] est renvoyée via
  /// [XlsxConversion.sheetName] pour que l'interface l'affiche.
  static XlsxConversion convertBytesToCsv(
    List<int> bytes, {
    String? sheetPath,
  }) {
    final sheets = listSheets(bytes);
    if (sheets.isEmpty) {
      throw const XlsxImportException('Aucune feuille lisible dans le classeur.');
    }

    final sheet = sheetPath == null
        ? sheets.first
        : sheets.firstWhere(
            (item) => item.path == sheetPath,
            orElse: () => throw XlsxImportException(
              'Feuille introuvable dans le classeur : $sheetPath',
            ),
          );

    final archive = ZipDecoder().decodeBytes(bytes);
    final file = archive.findFile(sheet.path);
    if (file == null) {
      throw XlsxImportException('Feuille introuvable : ${sheet.path}');
    }

    final workbook = archive.findFile('xl/workbook.xml');
    var date1904 = false;
    if (workbook != null) {
      final doc = _document(workbook.content as List<int>, 'Structure du classeur');
      for (final element in doc.findAllElements('workbookPr')) {
        date1904 = _attr(element, 'date1904') == '1' ||
            _attr(element, 'date1904').toLowerCase() == 'true';
      }
    }

    final strings = _sharedStrings(archive);
    final doc = _document(file.content as List<int>, 'Feuille ${sheet.name}');
    final rows = <List<String>>[];

    for (final row in doc.findAllElements('row')) {
      final cells = <int, String>{};
      var fallbackColumn = 0;
      for (final cell in row.findElements('c')) {
        final column = _columnIndex(_attr(cell, 'r'), fallbackColumn);
        fallbackColumn = column + 1;
        cells[column] = _cellValue(cell, strings, date1904, false);
      }
      if (cells.isEmpty) continue;

      final maxColumn = cells.keys.reduce((a, b) => a > b ? a : b);
      final values = List<String>.generate(
        maxColumn + 1,
        (index) => cells[index] ?? '',
      );
      rows.add(values);
    }

    if (rows.isEmpty) {
      throw const XlsxImportException('La feuille sélectionnée est vide.');
    }

    // Deuxième passe : les en-têtes sont maintenant connus, ce qui permet de
    // convertir uniquement les colonnes de date sans toucher aux montants.
    final header = rows.first;
    final dateColumns = <int>{
      for (var i = 0; i < header.length; i++)
        if (_normalizeHeader(header[i]).contains('date')) i,
    };
    if (dateColumns.isNotEmpty) {
      for (var rowIndex = 1; rowIndex < rows.length; rowIndex++) {
        for (final column in dateColumns) {
          if (column >= rows[rowIndex].length) continue;
          final raw = rows[rowIndex][column];
          if (RegExp(r'^\d+(\.\d+)?$').hasMatch(raw)) {
            final serial = double.tryParse(raw);
            if (serial != null && serial > 100 && serial < 100000) {
              final epoch = date1904
                  ? DateTime.utc(1904, 1, 1)
                  : DateTime.utc(1899, 12, 30);
              final date = epoch.add(Duration(days: serial.round()));
              rows[rowIndex][column] =
                  '${date.year}-${date.month.toString().padLeft(2, '0')}-'
                  '${date.day.toString().padLeft(2, '0')}';
            }
          }
        }
      }
    }

    final csv = const ListToCsvConverter(
      fieldDelimiter: ',',
      eol: '\n',
    ).convert(rows);

    return XlsxConversion(
      csvText: csv,
      sheetName: sheet.name,
      sheetCount: sheets.length,
    );
  }

  static String _normalizeHeader(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(RegExp(r'[àâä]'), 'a')
        .replaceAll(RegExp(r'[éèêë]'), 'e')
        .replaceAll(RegExp(r'[îï]'), 'i')
        .replaceAll(RegExp(r'[ôö]'), 'o')
        .replaceAll(RegExp(r'[ùûü]'), 'u');
  }
}

/// Résultat de conversion, avec l'identité de la feuille utilisée.
class XlsxConversion {
  final String csvText;
  final String sheetName;
  final int sheetCount;

  const XlsxConversion({
    required this.csvText,
    required this.sheetName,
    required this.sheetCount,
  });
}
