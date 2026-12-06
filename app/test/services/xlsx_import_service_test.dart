import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/xlsx_import_service.dart';

List<int> _zip(Map<String, String> files) {
  final archive = Archive();
  for (final entry in files.entries) {
    final bytes = utf8.encode(entry.value);
    archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
  }
  return ZipEncoder().encode(archive);
}

List<int> _workbook({bool twoSheets = false}) {
  final sheets = StringBuffer()
    ..write(
      '<sheet name="Relevé" sheetId="1" r:id="rId1"/>',
    );
  final rels = StringBuffer()
    ..write(
      '<Relationship Id="rId1" Target="worksheets/sheet1.xml"/>',
    );
  if (twoSheets) {
    sheets.write('<sheet name="Historique" sheetId="2" r:id="rId2"/>');
    rels.write('<Relationship Id="rId2" Target="worksheets/sheet2.xml"/>');
  }

  return _zip({
    'xl/workbook.xml':
        '<workbook xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<sheets>${sheets.toString()}</sheets></workbook>',
    'xl/_rels/workbook.xml.rels':
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '${rels.toString()}</Relationships>',
    'xl/sharedStrings.xml':
        '<sst><si><t>date</t></si><si><t>libellé</t></si>'
        '<si><t>montant</t></si><si><t>Courses</t></si></sst>',
    'xl/worksheets/sheet1.xml':
        '<worksheet><sheetData>'
        '<row r="1"><c r="A1" t="s"><v>0</v></c>'
        '<c r="B1" t="s"><v>1</v></c><c r="C1" t="s"><v>2</v></c></row>'
        '<row r="2"><c r="A2"><v>45672</v></c>'
        '<c r="B2" t="s"><v>3</v></c><c r="C2"><v>-10.5</v></c></row>'
        '</sheetData></worksheet>',
    if (twoSheets)
      'xl/worksheets/sheet2.xml':
          '<worksheet><sheetData><row r="1"><c r="A1" t="inlineStr">'
          '<is><t>Autre feuille</t></is></c></row></sheetData></worksheet>',
  });
}

void main() {
  group('XlsxImportService', () {
    test('liste les feuilles déclarées dans le classeur', () {
      final sheets = XlsxImportService.listSheets(_workbook(twoSheets: true));
      expect(sheets.map((s) => s.name), ['Relevé', 'Historique']);
    });

    test('convertit une feuille en CSV avec la date et le montant d’origine', () {
      final conversion = XlsxImportService.convertBytesToCsv(_workbook());
      expect(conversion.sheetName, 'Relevé');
      expect(conversion.csvText, contains('date,libellé,montant'));
      expect(conversion.csvText, contains('2025-01-15,Courses,-10.5'));
    });

    test('respecte la feuille explicitement choisie', () {
      final bytes = _workbook(twoSheets: true);
      final sheets = XlsxImportService.listSheets(bytes);
      final conversion = XlsxImportService.convertBytesToCsv(
        bytes,
        sheetPath: sheets.last.path,
      );
      expect(conversion.sheetName, 'Historique');
      expect(conversion.csvText, contains('Autre feuille'));
    });
  });
}
