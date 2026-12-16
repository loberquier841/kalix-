import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:xml/xml.dart';

import '../models/money.dart';
import 'import_service.dart';

/// Import de relevés bancaires (OFX, QIF, CAMT.053) sans connexion réseau.
///
/// Ces formats sont convertis en lignes CSV canoniques puis passés au même
/// pipeline que l'import CSV : détection de doublons, aperçu, validation
/// humaine et commit restent inchangés. Aucune donnée n'est envoyée en ligne.
class StatementImportException implements Exception {
  final String code;
  final String message;

  const StatementImportException(this.code, this.message);

  @override
  String toString() => message;
}

enum StatementFormat { ofx, qif, camt053 }

class StatementEntry {
  final DateTime date;
  final int amountCents;
  final String description;
  final String? category;
  final String? memo;
  final String? reference;

  const StatementEntry({
    required this.date,
    required this.amountCents,
    required this.description,
    this.category,
    this.memo,
    this.reference,
  });
}

class StatementParseResult {
  final StatementFormat format;
  final List<StatementEntry> entries;
  final List<String> warnings;
  final ImportAnalysis analysis;
  final String csvText;

  const StatementParseResult({
    required this.format,
    required this.entries,
    required this.warnings,
    required this.analysis,
    required this.csvText,
  });

  String get formatLabel {
    switch (format) {
      case StatementFormat.ofx:
        return 'OFX/QFX';
      case StatementFormat.qif:
        return 'QIF';
      case StatementFormat.camt053:
        return 'CAMT.053';
    }
  }
}

class StatementImportService {
  StatementImportService._();

  /// Détecte le format à partir du nom de fichier et/ou du contenu.
  static StatementFormat? detectFormat(String content, {String? fileName}) {
    final name = (fileName ?? '').toLowerCase();
    if (name.endsWith('.ofx') || name.endsWith('.qfx')) {
      return StatementFormat.ofx;
    }
    if (name.endsWith('.qif')) return StatementFormat.qif;
    if (name.endsWith('.xml')) {
      // Peut être CAMT.053 ; on confirme avec le contenu ci-dessous.
    }

    final trimmed = content.trimLeft();
    if (trimmed.startsWith('<?xml') || trimmed.startsWith('<Document')) {
      if (content.contains('BkToCstmrStmt') ||
          content.contains('Ntry') ||
          content.contains('camt.053')) {
        return StatementFormat.camt053;
      }
      if (content.contains('<OFX>')) return StatementFormat.ofx;
    }
    if (RegExp(r'<OFX>', caseSensitive: false).hasMatch(content) ||
        RegExp(r'<STMTTRN>', caseSensitive: false).hasMatch(content)) {
      return StatementFormat.ofx;
    }
    final lines = content.split(RegExp(r'\r?\n'));
    if (lines.any((l) => l.trim().startsWith('!Type:'))) {
      return StatementFormat.qif;
    }
    // Heuristique QIF : plusieurs lignes D/T/P/^.
    var qifSignals = 0;
    for (final line in lines) {
      final t = line.trim();
      if (t == '^' || t.startsWith('D') || t.startsWith('T') || t.startsWith('P')) {
        qifSignals++;
      }
    }
    if (qifSignals >= 6) return StatementFormat.qif;

    return null;
  }

  static Future<StatementParseResult> parseFile(
    File file, {
    Set<String> existingFingerprints = const {},
    Map<String, String> existingIds = const {},
  }) async {
    if (!await file.exists()) {
      throw const StatementImportException(
        'FILE_MISSING',
        'Fichier introuvable.',
      );
    }
    final bytes = await file.readAsBytes();
    if (bytes.length > 50 * 1024 * 1024) {
      throw const StatementImportException(
        'FILE_TOO_LARGE',
        'Fichier trop volumineux (50 Mo max).',
      );
    }
    final text = const Utf8Decoder(allowMalformed: true).convert(bytes);
    return parse(
      text,
      fileName: file.path.split(Platform.pathSeparator).last,
      existingFingerprints: existingFingerprints,
      existingIds: existingIds,
    );
  }

  static StatementParseResult parse(
    String content, {
    String? fileName,
    Set<String> existingFingerprints = const {},
    Map<String, String> existingIds = const {},
  }) {
    final format = detectFormat(content, fileName: fileName);
    if (format == null) {
      throw const StatementImportException(
        'UNKNOWN_FORMAT',
        'Format de relevé non reconnu (OFX, QIF ou CAMT.053 attendu).',
      );
    }

    final warnings = <String>[];
    final entries = <StatementEntry>[];

    switch (format) {
      case StatementFormat.ofx:
        _parseOfx(content, entries, warnings);
        break;
      case StatementFormat.qif:
        _parseQif(content, entries, warnings);
        break;
      case StatementFormat.camt053:
        _parseCamt(content, entries, warnings);
        break;
    }

    if (entries.isEmpty) {
      throw StatementImportException(
        'NO_TRANSACTIONS',
        'Aucune opération exploitable dans ce relevé.',
      );
    }

    final csvText = _toCsv(entries);
    final analysis = ImportService.analyzeCsv(
      csvText,
      existingFingerprints: existingFingerprints,
      existingIds: existingIds,
    );

    return StatementParseResult(
      format: format,
      entries: entries,
      warnings: warnings,
      analysis: analysis,
      csvText: csvText,
    );
  }

  static void _parseOfx(
    String content,
    List<StatementEntry> entries,
    List<String> warnings,
  ) {
    final blocks = RegExp(
      r'<STMTTRN>(.*?)</STMTTRN>',
      caseSensitive: false,
      dotAll: true,
    ).allMatches(content);

    var index = 0;
    for (final match in blocks) {
      index++;
      final block = match.group(1) ?? '';
      final dateRaw = _tag(block, 'DTPOSTED') ?? _tag(block, 'DTUSER');
      final amountRaw = _tag(block, 'TRNAMT');
      final name = _tag(block, 'NAME');
      final memo = _tag(block, 'MEMO');
      final fitId = _tag(block, 'FITID');

      final date = _parseOfxDate(dateRaw);
      final cents = amountRaw == null
          ? null
          : Money.tryParseToCents(amountRaw.trim());

      if (date == null || cents == null) {
        warnings.add('OFX ligne $index ignorée (date ou montant illisible).');
        continue;
      }

      final label = (name?.trim().isNotEmpty ?? false)
          ? name!.trim()
          : (memo?.trim().isNotEmpty ?? false)
              ? memo!.trim()
              : 'Opération OFX';

      entries.add(StatementEntry(
        date: date,
        amountCents: cents,
        description: label,
        memo: memo?.trim().isEmpty ?? true ? null : memo!.trim(),
        reference: fitId?.trim().isEmpty ?? true ? null : fitId!.trim(),
      ));
    }

    if (blocks.isEmpty) {
      warnings.add('Aucun bloc <STMTTRN> trouvé dans le fichier OFX.');
    }
  }

  static String? _tag(String block, String tag) {
    final match = RegExp(
      '<$tag[^>]*>([^<]*)',
      caseSensitive: false,
    ).firstMatch(block);
    final value = match?.group(1)?.trim();
    if (value == null || value.isEmpty) return null;
    return value;
  }

  static DateTime? _parseOfxDate(String? raw) {
    if (raw == null) return null;
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 8) return null;
    try {
      return DateTime(
        int.parse(digits.substring(0, 4)),
        int.parse(digits.substring(4, 6)),
        int.parse(digits.substring(6, 8)),
      );
    } catch (_) {
      return null;
    }
  }

  static void _parseQif(
    String content,
    List<StatementEntry> entries,
    List<String> warnings,
  ) {
    final lines = content.split(RegExp(r'\r?\n'));
    final fields = <String, String>{};
    var records = 0;
    final monthFirst = _qifIsMonthFirst(lines);

    void flush() {
      if (fields.isEmpty) return;
      records++;
      final dateRaw = fields['D'];
      final amountRaw = fields['T'] ?? fields['U'];
      final payee = fields['P'];
      final memo = fields['M'];
      final category = fields['L'];
      final reference = fields['N'];

      final date = _parseQifDate(dateRaw, monthFirst: monthFirst);
      final cents = amountRaw == null ? null : Money.tryParseToCents(amountRaw);

      if (date == null || cents == null) {
        warnings.add('QIF enregistrement $records ignoré (date ou montant illisible).');
        fields.clear();
        return;
      }

      final label = (payee?.trim().isNotEmpty ?? false)
          ? payee!.trim()
          : (memo?.trim().isNotEmpty ?? false)
              ? memo!.trim()
              : 'Opération QIF';

      entries.add(StatementEntry(
        date: date,
        amountCents: cents,
        description: label,
        category: category?.trim().isEmpty ?? true ? null : category!.trim(),
        memo: memo?.trim().isEmpty ?? true ? null : memo!.trim(),
        reference: reference?.trim().isEmpty ?? true ? null : reference!.trim(),
      ));
      fields.clear();
    }

    for (final rawLine in lines) {
      final line = rawLine.trimRight();
      if (line.trim().isEmpty) continue;
      if (line.trim() == '^') {
        flush();
        continue;
      }
      if (line.length < 2) continue;
      final code = line[0];
      final value = line.substring(1).trim();
      if ('DTPMLNUCAS'.contains(code)) {
        // Conserve la première valeur rencontrée pour un code dans un enregistrement.
        fields.putIfAbsent(code, () => value);
      }
    }
    flush();

    if (records == 0) {
      warnings.add('Aucun enregistrement QIF détecté.');
    }
  }

  /// Le QIF ne dit pas dans quel ordre sont écrites ses dates. Les banques
  /// françaises écrivent jour/mois ; on ne lit mois/jour que si le fichier
  /// contient une date qui ne peut pas se lire autrement (11/28/2026).
  static bool _qifIsMonthFirst(List<String> lines) {
    final pattern = RegExp(r"^D\s*(\d{1,2})/(\d{1,2})[/']\d{2,4}\s*$");
    for (final line in lines) {
      final match = pattern.firstMatch(line);
      if (match == null) continue;
      if (int.parse(match.group(1)!) <= 12 && int.parse(match.group(2)!) > 12) {
        return true;
      }
    }
    return false;
  }

  static DateTime? _parseQifDate(String? raw, {required bool monthFirst}) {
    if (raw == null) return null;
    final value = raw.trim();
    if (value.isEmpty) return null;

    // ISO direct.
    final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
    if (iso != null) {
      try {
        return DateTime(
          int.parse(iso.group(1)!),
          int.parse(iso.group(2)!),
          int.parse(iso.group(3)!),
        );
      } catch (_) {
        return null;
      }
    }

    // Formats JJ/MM/AAAA ou MM/JJ/AAAA selon le fichier (année sur 2 ou 4
    // chiffres, séparateur « ' » accepté).
    final cleaned = value.replaceAll("'", '/');
    final slash = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{2,4})$').firstMatch(cleaned);
    if (slash != null) {
      final a = int.tryParse(slash.group(1)!);
      final b = int.tryParse(slash.group(2)!);
      var y = int.tryParse(slash.group(3)!);
      if (a == null || b == null || y == null) return null;
      if (y < 100) y += (y >= 70 ? 1900 : 2000);

      int day;
      int month;
      if (monthFirst && a <= 12) {
        month = a;
        day = b;
      } else {
        day = a;
        month = b;
      }
      if (month < 1 || month > 12 || day < 1 || day > 31) return null;
      try {
        return DateTime(y, month, day);
      } catch (_) {
        return null;
      }
    }

    // Format compact YYYYMMDD.
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 8) {
      try {
        return DateTime(
          int.parse(digits.substring(0, 4)),
          int.parse(digits.substring(4, 6)),
          int.parse(digits.substring(6, 8)),
        );
      } catch (_) {
        return null;
      }
    }

    return null;
  }

  static void _parseCamt(
    String content,
    List<StatementEntry> entries,
    List<String> warnings,
  ) {
    XmlDocument document;
    try {
      document = XmlDocument.parse(content);
    } catch (e) {
      warnings.add('CAMT.053 illisible : $e');
      return;
    }

    final ntries = document.descendants
        .whereType<XmlElement>()
        .where((e) => e.name.local == 'Ntry')
        .toList();

    var index = 0;
    for (final ntry in ntries) {
      index++;
      final amtElement = _firstDescendant(ntry, 'Amt');
      final amountText = amtElement?.innerText.trim();
      final indicator = _firstDescendant(ntry, 'CdtDbtInd')?.innerText.trim();

      final dateElement = _firstDescendant(ntry, 'BookgDt') ??
          _firstDescendant(ntry, 'ValDt');
      final dateText = _dateFromElement(dateElement);

      final cents = amountText == null ? null : Money.tryParseToCents(amountText);
      final date = _parseIsoDate(dateText);

      if (cents == null || date == null) {
        warnings.add('CAMT entrée $index ignorée (date ou montant illisible).');
        continue;
      }

      final signedCents = (indicator == 'DBIT') ? -cents.abs() : cents.abs();

      final description = _camtDescription(ntry);
      final reference = _camtReference(ntry);

      entries.add(StatementEntry(
        date: date,
        amountCents: signedCents,
        description: description.isEmpty ? 'Opération CAMT' : description,
        memo: null,
        reference: reference,
      ));
    }

    if (ntries.isEmpty) {
      warnings.add('Aucune entrée <Ntry> trouvée dans le CAMT.053.');
    }
  }

  static XmlElement? _firstDescendant(XmlElement root, String localName) {
    for (final element in root.descendants.whereType<XmlElement>()) {
      if (element.name.local == localName) return element;
    }
    return null;
  }

  static String? _dateFromElement(XmlElement? element) {
    if (element == null) return null;
    final dt = _firstDescendant(element, 'Dt');
    if (dt != null) return dt.innerText.trim();
    final dtTm = _firstDescendant(element, 'DtTm');
    if (dtTm != null) return dtTm.innerText.trim().substring(0, 10);
    final text = element.innerText.trim();
    if (text.length >= 10) return text.substring(0, 10);
    return null;
  }

  static String _camtDescription(XmlElement ntry) {
    final ustrd = ntry.descendants
        .whereType<XmlElement>()
        .where((e) => e.name.local == 'Ustrd')
        .map((e) => e.innerText.trim())
        .where((s) => s.isNotEmpty)
        .join(' ');
    if (ustrd.isNotEmpty) return ustrd;

    final addtl = _firstDescendant(ntry, 'AddtlNtryInf')?.innerText.trim();
    if (addtl != null && addtl.isNotEmpty) return addtl;

    final addtlTx = _firstDescendant(ntry, 'AddtlTxInf')?.innerText.trim();
    if (addtlTx != null && addtlTx.isNotEmpty) return addtlTx;

    return '';
  }

  static String? _camtReference(XmlElement ntry) {
    for (final name in const [
      'AcctSvcrRef',
      'NtryRef',
      'EndToEndId',
      'TxId',
    ]) {
      final value = _firstDescendant(ntry, name)?.innerText.trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  static DateTime? _parseIsoDate(String? raw) {
    if (raw == null) return null;
    final value = raw.trim();
    if (value.length < 10) return null;
    final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(value);
    if (iso == null) return null;
    try {
      return DateTime(
        int.parse(iso.group(1)!),
        int.parse(iso.group(2)!),
        int.parse(iso.group(3)!),
      );
    } catch (_) {
      return null;
    }
  }

  static String _toCsv(List<StatementEntry> entries) {
    final rows = <List<String>>[
      ['date', 'libellé', 'montant', 'catégorie', 'notes'],
    ];
    for (final entry in entries) {
      final notes = [
        if (entry.memo != null && entry.memo!.trim().isNotEmpty) entry.memo!.trim(),
        if (entry.reference != null && entry.reference!.trim().isNotEmpty)
          'Réf: ${entry.reference!.trim()}',
      ].join(' · ');
      rows.add([
        DateFormat('yyyy-MM-dd').format(entry.date),
        entry.description,
        (entry.amountCents / 100).toStringAsFixed(2),
        entry.category ?? '',
        notes,
      ]);
    }
    return const ListToCsvConverter(
      fieldDelimiter: ';',
      eol: '\n',
    ).convert(rows);
  }
}
