import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:kalix/services/statement_import_service.dart';

void main() {
  const ofx = '''
OFXHEADER:100
DATA:OFXSGML
<OFX>
<BANKMSGSRSV1>
<STMTTRNSRSV1>
<STMTRS>
<BANKTRANLIST>
<STMTTRN>
<TRNTYPE>DEBIT
<DTPOSTED>20260115120000
<TRNAMT>-45.50
<FITID>abc123
<NAME>Courses
<MEMO>Supermarché
</STMTTRN>
<STMTTRN>
<TRNTYPE>CREDIT
<DTPOSTED>20260120
<TRNAMT>2500.00
<FITID>def456
<NAME>Salaire
</STMTTRN>
</BANKTRANLIST>
</STMTRS>
</STMTTRNSRSV1>
</BANKMSGSRSV1>
</OFX>
''';

  const qif = '''
!Type:Bank
D01/15/2026
T-45.50
P Courses
M Supermarché
^
D01/20/2026
T2500.00
PSalaire
^
''';

  const camt = '''
<?xml version="1.0" encoding="UTF-8"?>
<Document xmlns="urn:iso:std:iso:20022:tech:xsd:camt.053.001.02">
  <BkToCstmrStmt>
    <Stmt>
      <Ntry>
        <Amt Ccy="EUR">45.50</Amt>
        <CdtDbtInd>DBIT</CdtDbtInd>
        <BookgDt><Dt>2026-01-15</Dt></BookgDt>
        <NtryDtls><TxDtls><RmtInf><Ustrd>Courses</Ustrd></RmtInf></TxDtls></NtryDtls>
        <AcctSvcrRef>ref1</AcctSvcrRef>
      </Ntry>
      <Ntry>
        <Amt Ccy="EUR">2500.00</Amt>
        <CdtDbtInd>CRDT</CdtDbtInd>
        <BookgDt><Dt>2026-01-20</Dt></BookgDt>
        <AddtlNtryInf>Salaire</AddtlNtryInf>
      </Ntry>
    </Stmt>
  </BkToCstmrStmt>
</Document>
''';

  test('détecte les formats par extension et contenu', () {
    expect(
      StatementImportService.detectFormat(ofx, fileName: 'releve.ofx'),
      StatementFormat.ofx,
    );
    expect(
      StatementImportService.detectFormat(qif, fileName: 'releve.qif'),
      StatementFormat.qif,
    );
    expect(
      StatementImportService.detectFormat(camt, fileName: 'releve.xml'),
      StatementFormat.camt053,
    );
    expect(StatementImportService.detectFormat('hello world'), isNull);
  });

  test('parse un relevé OFX en deux opérations signées', () {
    final result = StatementImportService.parse(ofx, fileName: 'releve.ofx');

    expect(result.format, StatementFormat.ofx);
    expect(result.entries.length, 2);
    expect(result.entries.first.amountCents, -4550);
    expect(result.entries.first.description, 'Courses');
    expect(result.entries.last.amountCents, 250000);
    expect(result.analysis.report.totalRows, 2);
  });

  test('parse un relevé QIF en deux opérations', () {
    final result = StatementImportService.parse(qif, fileName: 'releve.qif');

    expect(result.format, StatementFormat.qif);
    expect(result.entries.length, 2);
    expect(result.entries.first.amountCents, -4550);
    expect(result.entries.last.amountCents, 250000);
  });

  test('parse un relevé CAMT.053 en deux opérations signées', () {
    final result = StatementImportService.parse(camt, fileName: 'releve.xml');

    expect(result.format, StatementFormat.camt053);
    expect(result.entries.length, 2);
    expect(result.entries.first.amountCents, -4550);
    expect(result.entries.first.reference, 'ref1');
    expect(result.entries.last.amountCents, 250000);
    expect(result.entries.last.description, 'Salaire');
  });

  test('rejette un format inconnu', () {
    expect(
      () => StatementImportService.parse('rien à voir ici'),
      throwsA(isA<StatementImportException>()),
    );
  });

  test('parse un fichier depuis le disque', () async {
    final dir = await Directory.systemTemp.createTemp('tena_stmt_');
    try {
      final file = File(p.join(dir.path, 'releve.ofx'));
      await file.writeAsString(ofx);
      final result = await StatementImportService.parseFile(file);
      expect(result.entries.length, 2);
    } finally {
      if (dir.existsSync()) await dir.delete(recursive: true);
    }
  });

  group('dates QIF des banques françaises', () {
    List<DateTime> dates(List<String> raw) => StatementImportService.parse(
          '!Type:Bank\n${[for (final d in raw) 'D$d\nT-12,50\nPCARTE\n^'].join('\n')}',
          fileName: 'releve.qif',
        ).entries.map((e) => e.date).toList();

    test('une date ambiguë se lit jour/mois', () {
      expect(dates(['05/12/2026']), [DateTime(2026, 12, 5)]);
    });

    test('un jour supérieur à 12 ailleurs dans le fichier confirme jour/mois', () {
      expect(dates(['03/11/2026', '28/11/2026']),
          [DateTime(2026, 11, 3), DateTime(2026, 11, 28)]);
    });

    test('un fichier manifestement américain reste mois/jour', () {
      expect(dates(['11/03/2026', '11/28/2026']),
          [DateTime(2026, 11, 3), DateTime(2026, 11, 28)]);
    });
  });
}
