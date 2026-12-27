import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:csv/csv.dart';

import '../models/csv_safe.dart';
import '../models/transaction.dart';

/// Exception métier d'import : code stable + message affichable.
class ImportException implements Exception {
  final String code;
  final String message;

  const ImportException(this.code, this.message);

  @override
  String toString() => message;
}

/// Analyse annulée explicitement par la personne.
class ImportCancelledException implements Exception {
  const ImportCancelledException();

  @override
  String toString() => 'Import annulé.';
}

/// Nature d'un doublon détecté.
///
/// La distinction est volontaire : une empreinte identique est un doublon
/// exact, tandis qu'un montant/date proche avec un libellé différent reste une
/// simple suspicion. L'interface ne doit jamais présenter les deux comme une
/// certitude.
enum ImportDuplicateKind {
  none,
  exactExisting,
  exactInFile,
  suspiciousExisting,
  suspiciousInFile,
  idUpdate,
}

/// Référence minimale d'une transaction déjà en base, utilisée pour la
/// déduplication exacte et rapprochée. Aucun contenu brut de fichier n'est
/// conservé.
class ExistingTransactionRef {
  final String id;
  final DateTime date;
  final int amountCentsSigned;
  final String description;
  final String category;

  const ExistingTransactionRef({
    required this.id,
    required this.date,
    required this.amountCentsSigned,
    required this.description,
    this.category = '',
  });
}

/// Résultat d'analyse d'un import (pré-validation), fidèle au commit.
class ImportAnalysis {
  final String separator;
  final bool hasHeader;
  final List<String> headers;
  final CsvColumnMapping mapping;
  final List<ImportRowResult> rows;
  final ImportReport report;

  /// Contexte de déduplication utilisé lors de l'analyse : il doit survivre
  /// à un changement de mapping, sinon les doublons disparaissent du rapport.
  final Set<String> existingFingerprints;
  final Map<String, String> existingIds;
  final List<ExistingTransactionRef> existingTransactions;
  final Set<String> knownCategories;
  final Set<String> knownAccountIds;
  final Map<String, String> categoryMapping;

  const ImportAnalysis({
    required this.separator,
    required this.hasHeader,
    required this.headers,
    required this.mapping,
    required this.rows,
    required this.report,
    this.existingFingerprints = const {},
    this.existingIds = const {},
    this.existingTransactions = const [],
    this.knownCategories = const {},
    this.knownAccountIds = const {},
    this.categoryMapping = const {},
  });

  int get exactDuplicates => rows
      .where(
        (r) =>
            r.duplicateKind == ImportDuplicateKind.exactExisting ||
            r.duplicateKind == ImportDuplicateKind.exactInFile,
      )
      .length;

  int get suspiciousDuplicates => rows
      .where(
        (r) =>
            r.duplicateKind == ImportDuplicateKind.suspiciousExisting ||
            r.duplicateKind == ImportDuplicateKind.suspiciousInFile,
      )
      .length;

  /// Catégories rencontrées qui n'existent pas encore dans KALIX.
  List<String> get unknownCategories {
    final out = <String>{};
    for (final row in rows) {
      final category = row.prepared?.category.trim() ?? '';
      if (category.isEmpty) continue;
      if (knownCategories.isEmpty) continue;
      if (!knownCategories.any(
        (known) => known.toLowerCase() == category.toLowerCase(),
      )) {
        out.add(category);
      }
    }
    final list = out.toList()..sort();
    return list;
  }

  /// Lignes prêtes à être commitées (hors doublons probables exclus et erreurs).
  List<PreparedTransaction> preparedTransactions({
    bool includeProbableDuplicates = false,
    bool includeExactDuplicates = false,
    bool includeSuspiciousDuplicates = false,
  }) {
    return rows
        .where((r) => r.prepared != null)
        .where((r) {
          if (r.status != ImportRowStatus.duplicateProbable) return true;
          if (includeProbableDuplicates) return true;
          final kind = r.duplicateKind;
          if (kind == ImportDuplicateKind.exactExisting ||
              kind == ImportDuplicateKind.exactInFile) {
            return includeExactDuplicates;
          }
          if (kind == ImportDuplicateKind.suspiciousExisting ||
              kind == ImportDuplicateKind.suspiciousInFile) {
            return includeSuspiciousDuplicates;
          }
          return false;
        })
        .map((r) => r.prepared!)
        .toList();
  }

  ImportAnalysis copyWithMapping(CsvColumnMapping newMapping) {
    return ImportService._remapRows(
      rawRows: rows.map((r) => r.rawRow).toList(),
      headers: headers,
      mapping: newMapping,
      hasHeader: hasHeader,
      separator: separator,
      existingFingerprints: existingFingerprints,
      existingIds: existingIds,
      existingTransactions: existingTransactions,
      knownCategories: knownCategories,
      knownAccountIds: knownAccountIds,
      categoryMapping: categoryMapping,
    );
  }

  /// Applique des corrections de lignes puis recalcule l'analyse complète
  /// (erreurs, catégories inconnues, doublons exacts et suspects).
  ImportAnalysis applyCorrections(Map<int, ImportRowCorrection> corrections) {
    if (corrections.isEmpty) return this;
    final rawRows = <List<dynamic>>[];
    for (final row in rows) {
      final correction = corrections[row.rowIndex];
      rawRows.add(
        correction == null
            ? row.rawRow
            : correction.applyToRawRow(row.rawRow, mapping),
      );
    }
    return ImportService._remapRows(
      rawRows: rawRows,
      headers: headers,
      mapping: mapping,
      hasHeader: hasHeader,
      separator: separator,
      existingFingerprints: existingFingerprints,
      existingIds: existingIds,
      existingTransactions: existingTransactions,
      knownCategories: knownCategories,
      knownAccountIds: knownAccountIds,
      categoryMapping: categoryMapping,
    );
  }
}

/// Correction appliquée à une ligne avant validation.
class ImportRowCorrection {
  final DateTime? date;
  final int? amountCentsSigned;
  final String? description;
  final String? category;
  final TransactionType? type;
  final String? notes;
  final bool? isDeleted;
  final String? accountId;
  final String? transferAccountId;

  const ImportRowCorrection({
    this.date,
    this.amountCentsSigned,
    this.description,
    this.category,
    this.type,
    this.notes,
    this.isDeleted,
    this.accountId,
    this.transferAccountId,
  });

  List<dynamic> applyToRawRow(
    List<dynamic> raw,
    CsvColumnMapping mapping,
  ) {
    final row = List<dynamic>.from(raw);
    void set(int index, String value) {
      if (index < 0) return;
      while (row.length <= index) {
        row.add('');
      }
      row[index] = value;
    }

    if (date != null) {
      set(
        mapping.dateIndex,
        '${date!.year.toString().padLeft(4, '0')}-'
        '${date!.month.toString().padLeft(2, '0')}-'
        '${date!.day.toString().padLeft(2, '0')}',
      );
    }
    if (amountCentsSigned != null) {
      if (mapping.amountCentsIndex >= 0) {
        set(mapping.amountCentsIndex, '${amountCentsSigned!}');
      }
      if (mapping.amountIndex >= 0) {
        set(
          mapping.amountIndex,
          (amountCentsSigned! / 100).toStringAsFixed(2),
        );
      }
      if (mapping.debitIndex >= 0) {
        set(
          mapping.debitIndex,
          amountCentsSigned! < 0
              ? (amountCentsSigned!.abs() / 100).toStringAsFixed(2)
              : '',
        );
      }
      if (mapping.creditIndex >= 0) {
        set(
          mapping.creditIndex,
          amountCentsSigned! > 0
              ? (amountCentsSigned! / 100).toStringAsFixed(2)
              : '',
        );
      }
    }
    if (description != null) set(mapping.labelIndex, description!);
    if (category != null) set(mapping.categoryIndex, category!);
    if (type != null) set(mapping.typeIndex, type!.name);
    if (notes != null) set(mapping.notesIndex, notes!);
    if (isDeleted != null) set(mapping.isDeletedIndex, isDeleted! ? '1' : '0');
    if (accountId != null) set(mapping.accountIndex, accountId!);
    if (transferAccountId != null) {
      set(mapping.transferAccountIndex, transferAccountId!);
    }
    return row;
  }
}

/// Mapping colonnes CSV -> champs internes.
/// index = -1 signifie non mappé.
class CsvColumnMapping {
  final int dateIndex;
  final int labelIndex;
  final int amountIndex;
  final int amountCentsIndex;
  final int debitIndex;
  final int creditIndex;
  final int directionIndex;
  final int categoryIndex;
  final int idIndex;
  final int typeIndex;
  final int isDeletedIndex;
  final int notesIndex;
  final int accountIndex;
  final int transferAccountIndex;
  final int recordTypeIndex;
  final int currencyIndex;
  final int tagsIndex;

  const CsvColumnMapping({
    this.dateIndex = -1,
    this.labelIndex = -1,
    this.amountIndex = -1,
    this.amountCentsIndex = -1,
    this.debitIndex = -1,
    this.creditIndex = -1,
    this.directionIndex = -1,
    this.categoryIndex = -1,
    this.idIndex = -1,
    this.typeIndex = -1,
    this.isDeletedIndex = -1,
    this.notesIndex = -1,
    this.accountIndex = -1,
    this.transferAccountIndex = -1,
    this.recordTypeIndex = -1,
    this.currencyIndex = -1,
    this.tagsIndex = -1,
  });

  bool get isCanonicalTenA =>
      idIndex >= 0 &&
      amountIndex >= 0 &&
      categoryIndex >= 0 &&
      labelIndex >= 0 &&
      dateIndex >= 0 &&
      typeIndex >= 0 &&
      isDeletedIndex >= 0;

  CsvColumnMapping copyWith({
    int? dateIndex,
    int? labelIndex,
    int? amountIndex,
    int? amountCentsIndex,
    int? debitIndex,
    int? creditIndex,
    int? directionIndex,
    int? categoryIndex,
    int? idIndex,
    int? typeIndex,
    int? isDeletedIndex,
    int? notesIndex,
    int? accountIndex,
    int? transferAccountIndex,
    int? recordTypeIndex,
    int? currencyIndex,
    int? tagsIndex,
  }) {
    return CsvColumnMapping(
      dateIndex: dateIndex ?? this.dateIndex,
      labelIndex: labelIndex ?? this.labelIndex,
      amountIndex: amountIndex ?? this.amountIndex,
      amountCentsIndex: amountCentsIndex ?? this.amountCentsIndex,
      debitIndex: debitIndex ?? this.debitIndex,
      creditIndex: creditIndex ?? this.creditIndex,
      directionIndex: directionIndex ?? this.directionIndex,
      categoryIndex: categoryIndex ?? this.categoryIndex,
      idIndex: idIndex ?? this.idIndex,
      typeIndex: typeIndex ?? this.typeIndex,
      isDeletedIndex: isDeletedIndex ?? this.isDeletedIndex,
      notesIndex: notesIndex ?? this.notesIndex,
      accountIndex: accountIndex ?? this.accountIndex,
      transferAccountIndex:
          transferAccountIndex ?? this.transferAccountIndex,
      recordTypeIndex: recordTypeIndex ?? this.recordTypeIndex,
      currencyIndex: currencyIndex ?? this.currencyIndex,
      tagsIndex: tagsIndex ?? this.tagsIndex,
    );
  }
}

enum ImportRowStatus { ready, error, duplicateProbable, updateById, ignored }

class PreparedTransaction {
  final String id;
  final int amountCentsSigned;
  final String category;
  final String description;
  final DateTime date;
  final TransactionType type;
  final String notes;
  final List<String> tags;
  final bool isDeleted;
  final bool canonicalIdUpdate;
  final bool preserveSignedAmount;
  final String fingerprint;
  final String accountId;
  final String? transferAccountId;
  final bool isReconciled;

  const PreparedTransaction({
    required this.id,
    required this.amountCentsSigned,
    required this.category,
    required this.description,
    required this.date,
    required this.type,
    required this.notes,
    this.tags = const [],
    required this.isDeleted,
    required this.canonicalIdUpdate,
    required this.preserveSignedAmount,
    required this.fingerprint,
    this.accountId = 'default',
    this.transferAccountId,
    this.isReconciled = false,
  });

  double get amountAbsEuros => (amountCentsSigned.abs()) / 100.0;

  /// Pour format canonique TENΛ (compat export/import), conserve le montant
  /// signé tel qu'attendu par les contrats existants.
  Transaction toTransaction({bool? preserveSignedAmount}) {
    final signed = preserveSignedAmount ?? this.preserveSignedAmount;
    final cents = signed ? amountCentsSigned : amountCentsSigned.abs();
    return Transaction(
      id: id,
      amountCents: cents,
      category: category,
      description: description,
      date: date,
      type: type,
      notes: notes,
      tags: tags,
      isDeleted: isDeleted,
      accountId: accountId,
      transferAccountId: transferAccountId,
      isReconciled: isReconciled,
    );
  }
}

class ImportRowResult {
  final int rowIndex;
  final List<dynamic> rawRow;
  final ImportRowStatus status;
  final PreparedTransaction? prepared;
  final List<String> errors;
  final String? duplicateOf; // id ou empreinte existante
  final bool canInclude;
  final ImportDuplicateKind duplicateKind;
  final String? duplicateReason;
  final double? duplicateScore;
  final List<String> warnings;

  const ImportRowResult({
    required this.rowIndex,
    required this.rawRow,
    required this.status,
    required this.prepared,
    required this.errors,
    required this.duplicateOf,
    required this.canInclude,
    this.duplicateKind = ImportDuplicateKind.none,
    this.duplicateReason,
    this.duplicateScore,
    this.warnings = const [],
  });
}

/// Résultat d'un import CSV (compat héritée)
class ImportResult {
  final bool success;
  final List<Transaction> transactions;
  final List<Map<String, dynamic>> errors;
  final ImportReport report;

  ImportResult({
    required this.success,
    required this.transactions,
    required this.errors,
    required this.report,
  });
}

/// Rapport d'import complet
class ImportReport {
  final int imported;
  final int ignored;
  final int modified;
  final int ambiguous;
  final int duplicates;
  final int errors;
  final bool isPartial;
  final List<int> yearsImported;
  final int totalRows;
  final int ready;
  final int duplicateProbable;
  final int updatesById;
  final int exactDuplicates;
  final int suspiciousDuplicates;
  final int ignoredRows;

  ImportReport({
    this.imported = 0,
    this.ignored = 0,
    this.modified = 0,
    this.ambiguous = 0,
    this.duplicates = 0,
    this.errors = 0,
    this.isPartial = false,
    this.yearsImported = const [],
    this.totalRows = 0,
    this.ready = 0,
    this.duplicateProbable = 0,
    this.updatesById = 0,
    this.exactDuplicates = 0,
    this.suspiciousDuplicates = 0,
    this.ignoredRows = 0,
  });
}

/// État du pipeline d'import (compat)
enum ImportStep {
  selection,
  analysis,
  detection,
  preview,
  validation,
  completion,
}

class ImportService {
  /// Taille maximale acceptée pour un fichier d'import (50 Mo).
  static const int maxImportBytes = 50 * 1024 * 1024;

  /// Nombre maximal de lignes analysées en une fois (protection mémoire).
  static const int maxImportRows = 200000;

  /// Mappage des headers CSV vers les champs internes (compat + détection)
  static const Map<String, String> csvHeaderMap = {
    'categorie': 'category',
    'catégorie': 'category',
    'category': 'category',
    'categories': 'category',
    'budget': 'budget',
    'budget annuel': 'budget',
    'prévu': 'budget',
    'prevu': 'budget',
    'dépense': 'debit',
    'depense': 'debit',
    'débit': 'debit',
    'debit': 'debit',
    'depensé': 'spent',
    'dépensé': 'spent',
    'depense montant': 'debit',
    'sortie': 'debit',
    'credit': 'credit',
    'crédit': 'credit',
    'recette': 'credit',
    'entree': 'credit',
    'entrée': 'credit',
    'restant': 'remaining',
    'reste': 'remaining',
    'personne': 'person',
    'person': 'person',
    'qui': 'person',
    'date': 'date',
    'date operation': 'date',
    'date opération': 'date',
    'date de l operation': 'date',
    'date de l’opération': 'date',
    'date valeur': 'date',
    'date comptable': 'date',
    'booking date': 'date',
    'bookingdate': 'date',
    'transaction date': 'date',
    'année': 'date',
    'annee': 'date',
    'montant': 'amount',
    'amount': 'amount',
    'value': 'amount',
    'somme': 'amount',
    'montant euros': 'amount',
    'montant eur': 'amount',
    'amount cents': 'amountcents',
    'amount_cents': 'amountcents',
    'amountcents': 'amountcents',
    'montant centimes': 'amountcents',
    'libellé': 'label',
    'libelle': 'label',
    'label': 'label',
    'description': 'label',
    'intitule': 'label',
    'intitulé': 'label',
    'nom': 'label',
    'memo': 'label',
    'notes': 'notes',
    'note': 'notes',
    'commentaire': 'notes',
    'tags': 'tags',
    'étiquettes': 'tags',
    'etiquettes': 'tags',
    'objectif': 'goal',
    'économies': 'goal',
    'economies': 'goal',
    'type': 'type',
    'sens': 'direction',
    'direction': 'direction',
    'debit/credit': 'direction',
    'débit/crédit': 'direction',
    'isdeleted': 'isdeleted',
    'is_deleted': 'isdeleted',
    'supprime': 'isdeleted',
    'supprimé': 'isdeleted',
    'deleted': 'isdeleted',
    'id': 'id',
    'identifiant': 'id',
    'transaction id': 'id',
    'transactionid': 'id',
    'account': 'account',
    'account id': 'account',
    'accountid': 'account',
    'account_id': 'account',
    'compte': 'account',
    'compte source': 'account',
    'source account': 'account',
    'transfer account': 'transferaccount',
    'transfer account id': 'transferaccount',
    'transferaccountid': 'transferaccount',
    'transfer_account_id': 'transferaccount',
    'compte destination': 'transferaccount',
    'compte de destination': 'transferaccount',
    'destination account': 'transferaccount',
    'contrepartie': 'transferaccount',
    'record type': 'recordtype',
    'record_type': 'recordtype',
    'recordtype': 'recordtype',
    'section': 'recordtype',
    'type de ligne': 'recordtype',
    'currency': 'currency',
    'devise': 'currency',
  };

  /// Normalise un header en lowercase trimmed
  static String normalizeHeader(String header) => header
      .replaceAll('\uFEFF', '')
      .replaceAll('\u00A0', ' ')
      .toLowerCase()
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');

  /// Parse un fichier CSV et extrait les données
  static Future<List<List<dynamic>>> parseCsvFile(File file) async {
    final bytes = await file.readAsBytes();
    var decoded = const Utf8Decoder(allowMalformed: true).convert(bytes);
    if (decoded.startsWith('\uFEFF')) decoded = decoded.substring(1);
    final sep = detectSeparator(decoded);
    return CsvToListConverter(
      fieldDelimiter: sep,
      shouldParseNumbers: false,
      allowInvalid: true,
    ).convert(decoded);
  }

  /// Détecte le séparateur le plus probable parmi `;`, tab, `,` et `|`.
  static String detectSeparator(String text) {
    final lines = text
        .split(RegExp(r'\r?\n'))
        .where((l) => l.trim().isNotEmpty)
        .take(20)
        .toList();
    if (lines.isEmpty) return ',';
    String best = ',';
    var bestScore = -1;
    for (final sep in [';', '\t', '|', ',']) {
      var score = 0;
      var consistent = true;
      int? cols;
      for (final l in lines) {
        final c = _countSep(l, sep);
        score += c;
        if (cols == null) {
          cols = c;
        } else if (c != cols && c > 0) {
          consistent = false;
        }
      }
      if (!consistent) score = (score * 0.8).round();
      if (score > bestScore) {
        bestScore = score;
        best = sep;
      }
    }
    return best;
  }

  static int _countSep(String line, String sep) {
    var count = 0;
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        inQuotes = !inQuotes;
      } else if (!inQuotes && ch == sep) {
        count++;
      }
    }
    return count;
  }

  /// Détecte le type de colonne (compat)
  static String? detectColumnType(String header, List<List<dynamic>> rows) {
    final norm = normalizeHeader(header);
    if (csvHeaderMap.containsKey(norm)) return csvHeaderMap[norm];
    if (rows.isNotEmpty) {
      for (final row in rows.take(5)) {
        for (final value in row) {
          if (value == null) continue;
          final s = value.toString().trim();
          if (RegExp(r'[-(]?\d[\d\s,.]*€?\)?$').hasMatch(s) &&
              RegExp(r'\d').hasMatch(s)) {
            return 'amount';
          }
          if (parseFrenchDate(s) != null || _parseIsoDate(s) != null) {
            return 'date';
          }
        }
      }
    }
    return null;
  }

  /// Convertit un montant en centimes entiers (jamais de calcul float métier).
  static int parseAmountToCents(dynamic value) {
    if (value == null) return 0;
    var s = value.toString().trim();
    if (s.isEmpty) return 0;
    var negative = false;
    if (s.startsWith('(') && s.endsWith(')')) {
      negative = true;
      s = s.substring(1, s.length - 1);
    }

    // Suffixes comptables : 45,00 D / 45,00 DR / 45,00 C / CR.
    final suffix = RegExp(r'\s*(CR|DR|C|D|DBIT|CREDIT|DÉBIT|CRÉDIT)$',
            caseSensitive: false)
        .firstMatch(s);
    if (suffix != null) {
      final code = suffix.group(1)!.toUpperCase();
      if (code == 'D' || code == 'DR' || code == 'DBIT' || code == 'DÉBIT') {
        negative = true;
      }
      s = s.substring(0, suffix.start).trim();
    }

    // Signe final (format comptable : 45,00-).
    if (s.endsWith('-')) {
      negative = true;
      s = s.substring(0, s.length - 1);
    }
    if (s.startsWith('-')) {
      negative = true;
      s = s.substring(1);
    }
    if (s.startsWith('+')) s = s.substring(1);
    s = s
        .replaceAll('€', '')
        .replaceAll('EUR', '')
        .replaceAll('Euros', '')
        .replaceAll('euros', '')
        .replaceAll('\u00A0', ' ')
        .replaceAll('\u202F', ' ')
        .replaceAll("'", '')
        .replaceAll('’', '')
        .replaceAll(' ', '')
        .trim();
    if (s.isEmpty) return 0;

    // Déterminer séparateur décimal
    final lastComma = s.lastIndexOf(',');
    final lastDot = s.lastIndexOf('.');
    String intPart;
    String decPart = '';
    if (lastComma >= 0 && lastDot >= 0) {
      if (lastComma > lastDot) {
        // 1.234,56
        intPart = s
            .substring(0, lastComma)
            .replaceAll('.', '')
            .replaceAll(',', '');
        decPart = s.substring(lastComma + 1);
      } else {
        // 1,234.56
        intPart = s
            .substring(0, lastDot)
            .replaceAll(',', '')
            .replaceAll('.', '');
        decPart = s.substring(lastDot + 1);
      }
    } else if (lastComma >= 0) {
      final digitsAfter = s.length - lastComma - 1;
      if (digitsAfter == 0 || digitsAfter == 1 || digitsAfter == 2) {
        intPart = s
            .substring(0, lastComma)
            .replaceAll('.', '')
            .replaceAll(',', '');
        decPart = s.substring(lastComma + 1);
      } else {
        intPart = s.replaceAll(',', '');
      }
    } else if (lastDot >= 0) {
      final digitsAfter = s.length - lastDot - 1;
      if (digitsAfter == 0 || digitsAfter == 1 || digitsAfter == 2) {
        intPart = s
            .substring(0, lastDot)
            .replaceAll(',', '')
            .replaceAll('.', '');
        decPart = s.substring(lastDot + 1);
      } else {
        intPart = s.replaceAll('.', '');
      }
    } else {
      intPart = s;
    }

    intPart = intPart.replaceAll(RegExp(r'[^\d]'), '');
    decPart = decPart.replaceAll(RegExp(r'[^\d]'), '');
    if (intPart.isEmpty) intPart = '0';
    if (decPart.length == 1) decPart = '${decPart}0';
    if (decPart.length > 2) decPart = decPart.substring(0, 2);
    if (decPart.isEmpty) decPart = '00';

    final cents = int.tryParse(intPart + decPart) ?? 0;
    return negative ? -cents : cents;
  }

  static const Map<String, int> _monthNumbers = {
    'jan': 1,
    'janv': 1,
    'janvier': 1,
    'feb': 2,
    'febr': 2,
    'févr': 2,
    'fevr': 2,
    'février': 2,
    'fevrier': 2,
    'mar': 3,
    'mars': 3,
    'apr': 4,
    'avr': 4,
    'avril': 4,
    'may': 5,
    'mai': 5,
    'jun': 6,
    'juin': 6,
    'jul': 7,
    'juil': 7,
    'juillet': 7,
    'aug': 8,
    'août': 8,
    'aout': 8,
    'sep': 9,
    'sept': 9,
    'septembre': 9,
    'oct': 10,
    'octobre': 10,
    'nov': 11,
    'novembre': 11,
    'dec': 12,
    'déc': 12,
    'decembre': 12,
    'décembre': 12,
  };

  /// Parse une date FR/internationale courante.
  ///
  /// L'ordre jour/mois est français par défaut (JJ/MM/AAAA). Une date dont le
  /// second nombre dépasse 12 est interprétée comme MM/JJ/AAAA, ce qui couvre
  /// les exports américains sans rendre les dates françaises ambiguës.
  static DateTime? parseFrenchDate(dynamic value) {
    if (value == null) return null;
    var s = value.toString().trim();
    if (s.isEmpty) return null;
    s = s.replaceAll('\u00A0', ' ').trim();

    // ISO complet (avec heure ou fuseau) : ne garder que la date.
    final isoDateTime = RegExp(
      r'^(\d{4})-(\d{2})-(\d{2})(?:[T\s].*)?$',
    ).firstMatch(s);
    if (isoDateTime != null) {
      return _validDate(
        int.parse(isoDateTime.group(1)!),
        int.parse(isoDateTime.group(2)!),
        int.parse(isoDateTime.group(3)!),
      );
    }

    // 20260115
    final compact = RegExp(r'^(\d{4})(\d{2})(\d{2})$').firstMatch(s);
    if (compact != null) {
      return _validDate(
        int.parse(compact.group(1)!),
        int.parse(compact.group(2)!),
        int.parse(compact.group(3)!),
      );
    }

    // 15/01/2026, 15-01-26, 15.01.2026 (avec heure éventuelle).
    final numeric = RegExp(
      r'^(\d{1,2})[/\.\-](\d{1,2})[/\.\-](\d{2,4})(?:[\sT].*)?$',
    ).firstMatch(s);
    if (numeric != null) {
      var a = int.parse(numeric.group(1)!);
      var b = int.parse(numeric.group(2)!);
      var y = int.parse(numeric.group(3)!);
      if (y < 100) y += (y >= 70 ? 1900 : 2000);
      int day;
      int month;
      if (a > 12 && b <= 12) {
        day = a;
        month = b;
      } else if (b > 12 && a <= 12) {
        month = a;
        day = b;
      } else {
        day = a;
        month = b;
      }
      return _validDate(y, month, day);
    }

    // 2026/01/15 ou 2026.01.15
    final ymd = RegExp(r'^(\d{4})[/\.\-](\d{1,2})[/\.\-](\d{1,2})$')
        .firstMatch(s);
    if (ymd != null) {
      return _validDate(
        int.parse(ymd.group(1)!),
        int.parse(ymd.group(2)!),
        int.parse(ymd.group(3)!),
      );
    }

    // 15 janv. 2026 / 15 January 2026 / Jan 15, 2026.
    final monthName = RegExp(
      r'^(\d{1,2})[\s\-\/\.]+([A-Za-zÀ-ÿ\.]+)[\s\-\/\.,]+(\d{2,4})$',
    ).firstMatch(s);
    if (monthName != null) {
      final day = int.parse(monthName.group(1)!);
      final month = _monthFromName(monthName.group(2)!);
      var year = int.parse(monthName.group(3)!);
      if (year < 100) year += (year >= 70 ? 1900 : 2000);
      if (month != null) return _validDate(year, month, day);
    }
    final monthFirst = RegExp(
      r'^([A-Za-zÀ-ÿ\.]+)[\s\-\/\.]+(\d{1,2})[\s\-\/\.,]+(\d{2,4})$',
    ).firstMatch(s);
    if (monthFirst != null) {
      final month = _monthFromName(monthFirst.group(1)!);
      final day = int.parse(monthFirst.group(2)!);
      var year = int.parse(monthFirst.group(3)!);
      if (year < 100) year += (year >= 70 ? 1900 : 2000);
      if (month != null) return _validDate(year, month, day);
    }

    // Numéro de série Excel (feuille de calcul convertie en texte).
    if (RegExp(r'^\d{5}(\.\d+)?$').hasMatch(s)) {
      final serial = double.tryParse(s);
      if (serial != null && serial > 20000 && serial < 80000) {
        final date = DateTime.utc(1899, 12, 30).add(
          Duration(days: serial.floor()),
        );
        return DateTime(date.year, date.month, date.day);
      }
    }

    try {
      final parsed = DateTime.parse(s);
      return DateTime(parsed.year, parsed.month, parsed.day);
    } catch (_) {
      return null;
    }
  }

  static int? _monthFromName(String raw) {
    final key = raw
        .toLowerCase()
        .replaceAll('.', '')
        .replaceAll('é', 'e')
        .replaceAll('û', 'u')
        .replaceAll('ô', 'o')
        .trim();
    final direct = _monthNumbers[key];
    if (direct != null) return direct;
    // Repli sur les trois premières lettres (sept. -> sep).
    if (key.length >= 3) {
      return _monthNumbers[key.substring(0, 3)];
    }
    return null;
  }

  static DateTime? _validDate(int year, int month, int day) {
    if (year < 1900 || year > 2200) return null;
    if (month < 1 || month > 12) return null;
    if (day < 1 || day > 31) return null;
    final date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }

  static DateTime? _parseIsoDate(String s) {
    final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
    if (iso == null) return null;
    return _validDate(
      int.parse(iso.group(1)!),
      int.parse(iso.group(2)!),
      int.parse(iso.group(3)!),
    );
  }

  /// Analyse complète d'un CSV (pipeline unique).
  ///
  /// [onProgress] reçoit (lignes traitées, total) environ toutes les 250
  /// lignes. [shouldCancel] est consulté au même rythme : dès qu'il renvoie
  /// `true`, l'analyse s'arrête par [ImportCancelledException] sans rien
  /// écrire. Aucune donnée ne quitte la mémoire locale.
  static ImportAnalysis analyzeCsv(
    String csvText, {
    CsvColumnMapping? mappingOverride,
    Set<String> existingFingerprints = const {},
    Map<String, String> existingIds = const {}, // id -> fingerprint
    List<ExistingTransactionRef> existingTransactions = const [],
    Set<String> knownCategories = const {},
    Set<String> knownAccountIds = const {},
    Map<String, String> categoryMapping = const {},
    void Function(int done, int total)? onProgress,
    bool Function()? shouldCancel,
  }) {
    if (csvText.trim().isEmpty) {
      throw const ImportException(
        'EMPTY_FILE',
        'Le fichier ne contient aucune donnée exploitable.',
      );
    }
    var text = csvText;
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    // Normalise les fins de ligne : évite qu'allowInvalid (csv 6.x) fusionne
    // les lignes avec le eol par défaut.
    text = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final separator = detectSeparator(text);
    List<List<dynamic>> table;
    try {
      table = CsvToListConverter(
        fieldDelimiter: separator,
        shouldParseNumbers: false,
        allowInvalid: true,
        eol: '\n',
      ).convert(text);
    } catch (error) {
      throw ImportException(
        'MALFORMED_CSV',
        'Fichier CSV illisible ou mal formé : $error',
      );
    }
    // Fallback défensif si le parse retourne une seule ligne alors que le texte
    // en contient plusieurs.
    if (table.length <= 1 && text.contains('\n')) {
      try {
        table = CsvToListConverter(
          fieldDelimiter: separator,
          shouldParseNumbers: false,
          eol: '\n',
        ).convert(text);
      } catch (_) {}
    }

    if (table.isEmpty) {
      return ImportAnalysis(
        separator: separator,
        hasHeader: false,
        headers: const [],
        mapping: const CsvColumnMapping(),
        rows: const [],
        report: ImportReport(totalRows: 0),
      );
    }
    if (table.length > maxImportRows + 1) {
      throw const ImportException(
        'TOO_MANY_ROWS',
        'Fichier trop volumineux : 200 000 lignes maximum par import.',
      );
    }

    // Détecter en-tête
    final first = table.first.map((e) => e?.toString() ?? '').toList();
    final firstNorm = first.map(normalizeHeader).toList();
    final hasHeader =
        firstNorm.any((h) => csvHeaderMap.containsKey(h)) ||
        _looksLikeHeader(first);

    final headers = hasHeader ? firstNorm : <String>[];
    final dataRows = hasHeader ? table.skip(1).toList() : table;

    final mapping = mappingOverride ?? detectMapping(headers, dataRows);

    return _remapRows(
      rawRows: dataRows,
      headers: headers,
      mapping: mapping,
      hasHeader: hasHeader,
      separator: separator,
      existingFingerprints: existingFingerprints,
      existingIds: existingIds,
      existingTransactions: existingTransactions,
      knownCategories: knownCategories,
      knownAccountIds: knownAccountIds,
      categoryMapping: categoryMapping,
      onProgress: onProgress,
      shouldCancel: shouldCancel,
    );
  }

  /// Analyse un fichier d'export KALIX JSON (transactions uniquement).
  ///
  /// Les autres sections (budgets, objectifs…) ne sont pas importées par ce
  /// pipeline : la restauration complète reste le rôle des sauvegardes.
  static ImportAnalysis analyzeKalixJson(
    String jsonText, {
    Set<String> existingFingerprints = const {},
    Map<String, String> existingIds = const {},
    List<ExistingTransactionRef> existingTransactions = const [],
    Set<String> knownCategories = const {},
    Set<String> knownAccountIds = const {},
    Map<String, String> categoryMapping = const {},
    void Function(int done, int total)? onProgress,
    bool Function()? shouldCancel,
  }) {
    Map<String, dynamic> root;
    try {
      final decoded = jsonDecode(jsonText);
      if (decoded is! Map) {
        throw const FormatException('racine JSON invalide');
      }
      root = Map<String, dynamic>.from(decoded);
    } catch (error) {
      throw ImportException(
        'MALFORMED_JSON',
        'Fichier JSON illisible : $error',
      );
    }

    final format = '${root['format'] ?? ''}';
    if (format != 'kalix_export' && format != 'tena_budget_export') {
      throw const ImportException(
        'UNKNOWN_JSON_FORMAT',
        'Ce fichier JSON n’est pas un export KALIX reconnu.',
      );
    }
    final data = root['data'];
    if (data is! Map) {
      throw const ImportException(
        'INVALID_JSON_EXPORT',
        'Export KALIX incomplet : section data absente.',
      );
    }
    final rawTransactions = data['transactions'];
    if (rawTransactions is! List || rawTransactions.isEmpty) {
      throw const ImportException(
        'NO_TRANSACTIONS',
        'Cet export ne contient aucune transaction.',
      );
    }

    final rows = <List<dynamic>>[
      const [
        'record_type',
        'id',
        'date',
        'amount',
        'amount_cents',
        'category',
        'description',
        'type',
        'isDeleted',
        'notes',
        'accountId',
        'transferAccountId',
      ],
    ];
    for (final raw in rawTransactions) {
      if (raw is! Map) continue;
      final item = Map<String, dynamic>.from(raw);
      final dateRaw = '${item['date'] ?? ''}';
      final date = parseFrenchDate(dateRaw);
      final cents = (item['amountCents'] as num?)?.toInt() ??
          (item['amount_cents'] as num?)?.toInt();
      final amountEuros = cents != null
          ? (cents / 100).toStringAsFixed(2)
          : '${item['amount'] ?? ''}';
      final type = '${item['type'] ?? ''}';
      final signedAmount = cents != null
          ? (type == 'expense' ? -cents.abs() : cents.abs())
          : null;
      rows.add([
        'transaction',
        '${item['id'] ?? ''}',
        date == null ? dateRaw : _isoDate(date),
        signedAmount == null
            ? amountEuros
            : (signedAmount / 100).toStringAsFixed(2),
        signedAmount == null ? '' : '$signedAmount',
        '${item['category'] ?? ''}',
        '${item['description'] ?? ''}',
        type,
        item['isDeleted'] == true ? '1' : '${item['isDeleted'] ?? 0}',
        '${item['notes'] ?? ''}',
        '${item['accountId'] ?? 'default'}',
        '${item['transferAccountId'] ?? ''}',
      ]);
    }

    final csv = const ListToCsvConverter(eol: '\n').convert(rows);
    return analyzeCsv(
      csv,
      existingFingerprints: existingFingerprints,
      existingIds: existingIds,
      existingTransactions: existingTransactions,
      knownCategories: knownCategories,
      knownAccountIds: knownAccountIds,
      categoryMapping: categoryMapping,
      onProgress: onProgress,
      shouldCancel: shouldCancel,
    );
  }

  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static bool _looksLikeHeader(List<String> row) {
    if (row.isEmpty) return false;
    var nonNumeric = 0;
    for (final c in row) {
      final s = c.trim();
      if (s.isEmpty) continue;
      if (double.tryParse(s.replaceAll(',', '.')) == null &&
          parseFrenchDate(s) == null) {
        nonNumeric++;
      }
    }
    return nonNumeric >= (row.length / 2).ceil();
  }

  static CsvColumnMapping detectMapping(
    List<String> headers,
    List<List<dynamic>> dataRows,
  ) {
    var m = const CsvColumnMapping();
    for (var i = 0; i < headers.length; i++) {
      final field = csvHeaderMap[normalizeHeader(headers[i])];
      if (field == null) continue;
      m = _applyField(m, field, i);
    }
    // Fallbacks heuristiques si champs critiques absents
    if (headers.isEmpty && dataRows.isNotEmpty) {
      final row = dataRows.first;
      for (var i = 0; i < row.length; i++) {
        final v = row[i]?.toString().trim() ?? '';
        if (m.dateIndex < 0 && parseFrenchDate(v) != null) {
          m = m.copyWith(dateIndex: i);
        } else if (m.amountIndex < 0 &&
            m.debitIndex < 0 &&
            RegExp(r'^[-+(]?\d').hasMatch(v)) {
          m = m.copyWith(amountIndex: i);
        } else if (m.labelIndex < 0 &&
            v.isNotEmpty &&
            parseFrenchDate(v) == null) {
          m = m.copyWith(labelIndex: i);
        }
      }
    }
    return m;
  }

  static CsvColumnMapping _applyField(CsvColumnMapping m, String field, int i) {
    switch (field) {
      case 'date':
        return m.dateIndex < 0 ? m.copyWith(dateIndex: i) : m;
      case 'label':
        return m.labelIndex < 0 ? m.copyWith(labelIndex: i) : m;
      case 'amount':
        return m.amountIndex < 0 ? m.copyWith(amountIndex: i) : m;
      case 'amountcents':
        return m.amountCentsIndex < 0
            ? m.copyWith(amountCentsIndex: i)
            : m;
      case 'debit':
      case 'spent':
        return m.debitIndex < 0 ? m.copyWith(debitIndex: i) : m;
      case 'credit':
        return m.creditIndex < 0 ? m.copyWith(creditIndex: i) : m;
      case 'direction':
        return m.directionIndex < 0 ? m.copyWith(directionIndex: i) : m;
      case 'category':
        return m.categoryIndex < 0 ? m.copyWith(categoryIndex: i) : m;
      case 'id':
        return m.idIndex < 0 ? m.copyWith(idIndex: i) : m;
      case 'type':
        return m.typeIndex < 0 ? m.copyWith(typeIndex: i) : m;
      case 'isdeleted':
        return m.isDeletedIndex < 0 ? m.copyWith(isDeletedIndex: i) : m;
      case 'notes':
        return m.notesIndex < 0 ? m.copyWith(notesIndex: i) : m;
      case 'tags':
        return m.tagsIndex < 0 ? m.copyWith(tagsIndex: i) : m;
      case 'account':
        return m.accountIndex < 0 ? m.copyWith(accountIndex: i) : m;
      case 'transferaccount':
        return m.transferAccountIndex < 0
            ? m.copyWith(transferAccountIndex: i)
            : m;
      case 'recordtype':
        return m.recordTypeIndex < 0 ? m.copyWith(recordTypeIndex: i) : m;
      case 'currency':
        return m.currencyIndex < 0 ? m.copyWith(currencyIndex: i) : m;
      default:
        return m;
    }
  }

  static ImportAnalysis _remapRows({
    required List<List<dynamic>> rawRows,
    required List<String> headers,
    required CsvColumnMapping mapping,
    required bool hasHeader,
    required String separator,
    Set<String> existingFingerprints = const {},
    Map<String, String> existingIds = const {},
    List<ExistingTransactionRef> existingTransactions = const [],
    Set<String> knownCategories = const {},
    Set<String> knownAccountIds = const {},
    Map<String, String> categoryMapping = const {},
    void Function(int done, int total)? onProgress,
    bool Function()? shouldCancel,
  }) {
    final results = <ImportRowResult>[];
    final seenFingerprints = <String>{...existingFingerprints};
    final seenIds = <String>{};
    final duplicateIndex = _DuplicateIndex();
    for (final ref in existingTransactions) {
      duplicateIndex.add(ref, existing: true);
    }
    final years = <int>{};
    var ready = 0;
    var errors = 0;
    var dups = 0;
    var updates = 0;
    var ignored = 0;
    var exact = 0;
    var suspicious = 0;

    for (var i = 0; i < rawRows.length; i++) {
      if (shouldCancel != null && shouldCancel()) {
        throw const ImportCancelledException();
      }
      if (onProgress != null && (i % 250 == 0 || i == rawRows.length - 1)) {
        onProgress(i + 1, rawRows.length);
      }

      final row = rawRows[i];
      final rowIndex = (hasHeader ? i + 2 : i + 1);
      if (_isRowEmpty(row)) continue;

      final res = _parseRow(
        row: row,
        rowIndex: rowIndex,
        mapping: mapping,
        existingIds: existingIds,
        seenFingerprints: seenFingerprints,
        seenIds: seenIds,
        duplicateIndex: duplicateIndex,
        knownCategories: knownCategories,
        knownAccountIds: knownAccountIds,
        categoryMapping: categoryMapping,
      );
      results.add(res);
      if (res.status == ImportRowStatus.error) errors++;
      if (res.status == ImportRowStatus.ignored) ignored++;
      if (res.status == ImportRowStatus.duplicateProbable) {
        dups++;
        if (res.duplicateKind == ImportDuplicateKind.exactExisting ||
            res.duplicateKind == ImportDuplicateKind.exactInFile) {
          exact++;
        } else {
          suspicious++;
        }
        if (res.prepared != null) ready++; // incluable
      }
      if (res.status == ImportRowStatus.updateById) {
        updates++;
        ready++;
      }
      if (res.status == ImportRowStatus.ready) ready++;
      if (res.prepared != null) {
        years.add(res.prepared!.date.year);
        if (res.status == ImportRowStatus.ready ||
            res.status == ImportRowStatus.updateById) {
          duplicateIndex.add(
            ExistingTransactionRef(
              id: res.prepared!.id,
              date: res.prepared!.date,
              amountCentsSigned: res.prepared!.amountCentsSigned,
              description: res.prepared!.description,
              category: res.prepared!.category,
            ),
            existing: false,
          );
        }
      }
    }

    return ImportAnalysis(
      separator: separator,
      hasHeader: hasHeader,
      headers: headers,
      mapping: mapping,
      rows: results,
      report: ImportReport(
        totalRows: results.length,
        ready: ready,
        duplicateProbable: dups,
        updatesById: updates,
        errors: errors,
        ignored: ignored,
        ignoredRows: ignored,
        exactDuplicates: exact,
        suspiciousDuplicates: suspicious,
        isPartial: errors > 0,
        yearsImported: years.toList()..sort(),
      ),
      existingFingerprints: Set<String>.unmodifiable(existingFingerprints),
      existingIds: Map<String, String>.unmodifiable(existingIds),
      existingTransactions: List<ExistingTransactionRef>.unmodifiable(
        existingTransactions,
      ),
      knownCategories: Set<String>.unmodifiable(knownCategories),
      knownAccountIds: Set<String>.unmodifiable(knownAccountIds),
      categoryMapping: Map<String, String>.unmodifiable(categoryMapping),
    );
  }

  static bool _isRowEmpty(List<dynamic> row) {
    return row.every((c) => c == null || c.toString().trim().isEmpty);
  }

  static const Set<String> _transactionRecordTypes = {
    'transaction',
    'transactions',
    'operation',
    'operations',
    'opération',
    'opérations',
    'tx',
    'mouvement',
    'mouvements',
    'ligne',
    'entry',
    'entries',
  };

  static ImportRowResult _parseRow({
    required List<dynamic> row,
    required int rowIndex,
    required CsvColumnMapping mapping,
    required Map<String, String> existingIds,
    required Set<String> seenFingerprints,
    required Set<String> seenIds,
    required _DuplicateIndex duplicateIndex,
    required Set<String> knownCategories,
    required Set<String> knownAccountIds,
    required Map<String, String> categoryMapping,
  }) {
    final errs = <String>[];
    final warnings = <String>[];
    String? cell(int idx) {
      if (idx < 0 || idx >= row.length) return null;
      final v = row[idx]?.toString();
      return v == null ? null : csvUnsafe(v);
    }

    // Un export multi-sections contient des lignes budget/objectif : elles ne
    // doivent jamais être transformées en transactions.
    final recordType = cell(mapping.recordTypeIndex)?.trim().toLowerCase() ?? '';
    if (recordType.isNotEmpty &&
        !_transactionRecordTypes.contains(recordType)) {
      return ImportRowResult(
        rowIndex: rowIndex,
        rawRow: row,
        status: ImportRowStatus.ignored,
        prepared: null,
        errors: const [],
        duplicateOf: null,
        canInclude: false,
      );
    }

    // Date
    DateTime? date;
    final dateRaw = cell(mapping.dateIndex);
    if (dateRaw != null && dateRaw.trim().isNotEmpty) {
      date = parseFrenchDate(dateRaw);
      if (date == null) errs.add('Date invalide: "$dateRaw"');
    } else if (mapping.dateIndex >= 0) {
      errs.add('Date manquante');
    } else {
      date = DateTime.now();
      errs.add('Colonne date non mappée (date du jour appliquée)');
    }

    // Type explicite (canonique) — pré-calcul pour l'inférence montant.
    final typeRaw = cell(mapping.typeIndex)?.trim().toLowerCase();
    var hasExplicitType = false;
    TransactionType? explicitType;
    if (typeRaw != null && typeRaw.isNotEmpty) {
      hasExplicitType = true;
      switch (typeRaw) {
        case 'income':
        case 'revenu':
        case 'revenus':
        case 'entrée':
        case 'entree':
          explicitType = TransactionType.income;
          break;
        case 'expense':
        case 'depense':
        case 'dépense':
        case 'sortie':
          explicitType = TransactionType.expense;
          break;
        case 'transfer':
        case 'virement':
        case 'transfert':
        case 'internal transfer':
        case 'mouvement interne':
          explicitType = TransactionType.transfer;
          break;
        case 'refund':
        case 'remboursement':
          explicitType = TransactionType.refund;
          break;
        default:
          errs.add('Type invalide: "$typeRaw"');
      }
    }

    // Montant (centimes signés)
    int? amountCents;
    TransactionType type = explicitType ?? TransactionType.expense;
    final amountCentsRaw = cell(mapping.amountCentsIndex);
    final hasDebitCredit = mapping.debitIndex >= 0 || mapping.creditIndex >= 0;

    if (amountCentsRaw != null && amountCentsRaw.trim().isNotEmpty) {
      final cleaned = amountCentsRaw.replaceAll(RegExp(r'[^0-9\-+]'), '');
      amountCents = int.tryParse(cleaned);
      if (amountCents == null) {
        errs.add('Montant en centimes invalide: "$amountCentsRaw"');
      }
    } else if (hasDebitCredit) {
      final debitRaw = cell(mapping.debitIndex);
      final creditRaw = cell(mapping.creditIndex);
      final debitCents = (debitRaw != null && debitRaw.trim().isNotEmpty)
          ? parseAmountToCents(debitRaw).abs()
          : 0;
      final creditCents = (creditRaw != null && creditRaw.trim().isNotEmpty)
          ? parseAmountToCents(creditRaw).abs()
          : 0;
      final debitFilled =
          debitRaw != null && debitRaw.trim().isNotEmpty && debitCents != 0;
      final creditFilled =
          creditRaw != null && creditRaw.trim().isNotEmpty && creditCents != 0;
      if (debitFilled && creditFilled) {
        errs.add('Ambiguïté: débit et crédit renseignés simultanément');
      } else {
        amountCents = creditCents - debitCents;
        if (creditCents > 0) type = TransactionType.income;
        if (debitCents > 0) type = TransactionType.expense;
      }
    } else {
      final amtRaw = cell(mapping.amountIndex);
      if (amtRaw != null && amtRaw.trim().isNotEmpty) {
        final trimmed = amtRaw.trim();
        final looksNumeric = RegExp(r'\d').hasMatch(trimmed) &&
            RegExp(
              r'^[\s\-+()0-9.,€A-Za-z\u00A0\u202F\u2019\u0027]+$',
            ).hasMatch(trimmed);
        if (!looksNumeric) {
          errs.add('Montant invalide: "$amtRaw"');
        } else {
          amountCents = parseAmountToCents(amtRaw);
          if (!hasExplicitType) {
            type = amountCents < 0
                ? TransactionType.expense
                : (amountCents > 0
                      ? TransactionType.income
                      : TransactionType.expense);
          }
        }
      } else if (mapping.amountIndex >= 0) {
        errs.add('Montant manquant');
      } else {
        errs.add('Colonne montant/débit/crédit non mappée');
      }
    }

    // Colonne « sens » (D/C) : elle prime sur le signe du montant.
    final directionRaw = cell(mapping.directionIndex)?.trim().toLowerCase();
    if (amountCents != null &&
        directionRaw != null &&
        directionRaw.isNotEmpty) {
      const debits = {
        'd',
        'dr',
        'debit',
        'débit',
        'db',
        'dbtr',
        'out',
        'sortie',
        'expense',
        'dépense',
        'depense',
      };
      const credits = {
        'c',
        'cr',
        'credit',
        'crédit',
        'in',
        'entree',
        'entrée',
        'income',
        'revenu',
      };
      if (debits.contains(directionRaw)) {
        amountCents = -amountCents.abs();
        if (!hasExplicitType) type = TransactionType.expense;
      } else if (credits.contains(directionRaw)) {
        amountCents = amountCents.abs();
        if (!hasExplicitType) type = TransactionType.income;
      }
    }

    // Un virement est un mouvement interne : son montant est stocké positif,
    // le sens est porté par les comptes source/destination.
    if (type == TransactionType.transfer && amountCents != null) {
      amountCents = amountCents.abs();
    }

    final labelRaw = cell(mapping.labelIndex)?.trim() ?? '';
    var categoryRaw = cell(mapping.categoryIndex)?.trim() ?? '';
    final mappedCategory = categoryMapping[categoryRaw] ??
        categoryMapping[categoryRaw.toLowerCase()];
    if (mappedCategory != null && mappedCategory.trim().isNotEmpty) {
      categoryRaw = mappedCategory.trim();
    }
    final notesRaw = cell(mapping.notesIndex)?.trim() ?? '';
    final isDeletedRaw = cell(mapping.isDeletedIndex)?.trim().toLowerCase() ??
        '0';
    final isDeleted = {
      '1',
      'true',
      'oui',
      'yes',
      'deleted',
      'supprimé',
      'supprime',
    }.contains(isDeletedRaw);

    if (errs.any(
      (e) =>
          e.startsWith('Date invalide') ||
          e.startsWith('Date manquante') ||
          e.startsWith('Montant manquant') ||
          e.startsWith('Montant invalide') ||
          e.startsWith('Montant en centimes') ||
          e.startsWith('Type invalide') ||
          e.contains('non mappée') ||
          e.startsWith('Ambiguïté'),
    )) {
      return ImportRowResult(
        rowIndex: rowIndex,
        rawRow: row,
        status: ImportRowStatus.error,
        prepared: null,
        errors: errs,
        duplicateOf: null,
        canInclude: false,
        warnings: warnings,
      );
    }

    date ??= DateTime.now();
    amountCents ??= 0;
    final category = categoryRaw.isNotEmpty ? categoryRaw : 'Autre';
    final description = labelRaw.isNotEmpty ? labelRaw : 'Ligne $rowIndex';

    if (knownCategories.isNotEmpty &&
        !knownCategories.any(
          (known) => known.toLowerCase() == category.toLowerCase(),
        )) {
      warnings.add('Catégorie inconnue : « $category »');
    }

    var accountId = cell(mapping.accountIndex)?.trim() ?? '';
    var transferAccountId =
        cell(mapping.transferAccountIndex)?.trim() ?? '';
    if (accountId.isEmpty) {
      accountId = 'default';
    } else if (knownAccountIds.isNotEmpty &&
        !knownAccountIds.contains(accountId)) {
      warnings.add('Compte inconnu : « $accountId » (compte principal utilisé)');
      accountId = 'default';
    }
    if (transferAccountId.isNotEmpty &&
        knownAccountIds.isNotEmpty &&
        !knownAccountIds.contains(transferAccountId)) {
      warnings.add(
        'Compte de destination inconnu : « $transferAccountId » (ignoré)',
      );
      transferAccountId = '';
    }

    // Empreinte canonique identique à celle calculée pour la base : les euros
    // signés et la catégorie ne doivent jamais faire varier le résultat.
    final signedAmountCents = type == TransactionType.expense
        ? -amountCents.abs()
        : amountCents.abs();
    final fingerprint = ImportService.fingerprintFor(
      date: date,
      amountCents: signedAmountCents,
      description: description,
    );

    final explicitId = cell(mapping.idIndex)?.trim() ?? '';
    final canonicalFormat = mapping.idIndex >= 0 && mapping.typeIndex >= 0;

    String id;
    ImportRowStatus status = ImportRowStatus.ready;
    var canonicalIdUpdate = false;
    String? duplicateOf;
    var duplicateKind = ImportDuplicateKind.none;
    String? duplicateReason;
    double? duplicateScore;

    if (canonicalFormat && explicitId.isNotEmpty) {
      id = explicitId;
      if (existingIds.containsKey(id)) {
        status = ImportRowStatus.updateById;
        canonicalIdUpdate = true;
        duplicateOf = 'id:$id';
        duplicateKind = ImportDuplicateKind.idUpdate;
        duplicateReason = 'Identifiant KALIX déjà présent : mise à jour';
      } else if (seenIds.contains(id)) {
        status = ImportRowStatus.duplicateProbable;
        duplicateOf = 'id:$id';
        duplicateKind = ImportDuplicateKind.exactInFile;
        duplicateReason = 'Identifiant déjà présent dans ce fichier';
        id = _deterministicId(fingerprint, rowIndex, salt: 'dupid');
      }
      // ID explicite: MAJ si connu (commit vérifie portée userId), sinon
      // insertion sûre avec cet ID (aucun remplacement d'une autre transaction).
    } else if (explicitId.isNotEmpty) {
      id = explicitId;
      if (seenIds.contains(id)) {
        status = ImportRowStatus.duplicateProbable;
        duplicateOf = 'id:$id';
        duplicateKind = ImportDuplicateKind.exactInFile;
        duplicateReason = 'Identifiant déjà présent dans ce fichier';
        id = _deterministicId(fingerprint, rowIndex, salt: 'dupid');
      }
    } else {
      id = _deterministicId(fingerprint, rowIndex);
    }
    if (explicitId.isNotEmpty) seenIds.add(explicitId);

    // Doublon exact (empreinte identique), puis suspicion (même montant et
    // date proche avec un libellé similaire ou identique).
    if (status == ImportRowStatus.ready) {
      final exactMatch = duplicateIndex.findExact(fingerprint);
      if (exactMatch != null) {
        status = ImportRowStatus.duplicateProbable;
        duplicateKind = exactMatch.existing
            ? ImportDuplicateKind.exactExisting
            : ImportDuplicateKind.exactInFile;
        duplicateOf = exactMatch.id;
        duplicateReason = 'Même date, montant et libellé';
        id = _deterministicId(fingerprint, rowIndex, salt: 'dup');
      } else if (seenFingerprints.contains(fingerprint)) {
        status = ImportRowStatus.duplicateProbable;
        duplicateKind = ImportDuplicateKind.exactExisting;
        duplicateOf = 'empreinte';
        duplicateReason = 'Même date, montant et libellé';
        id = _deterministicId(fingerprint, rowIndex, salt: 'dup');
      } else {
        final suspicious = duplicateIndex.findSuspicious(
          date: date,
          amountCentsSigned: signedAmountCents,
          description: description,
        );
        if (suspicious != null) {
          status = ImportRowStatus.duplicateProbable;
          duplicateKind = suspicious.existing
              ? ImportDuplicateKind.suspiciousExisting
              : ImportDuplicateKind.suspiciousInFile;
          duplicateOf = suspicious.id;
          duplicateReason = suspicious.reason;
          duplicateScore = suspicious.score;
          id = _deterministicId(fingerprint, rowIndex, salt: 'sus');
        } else {
          seenFingerprints.add(fingerprint);
        }
      }
    } else if (status == ImportRowStatus.updateById) {
      seenFingerprints.add(fingerprint);
    }

    final preserveSigned = hasExplicitType ||
        mapping.amountCentsIndex >= 0 ||
        (mapping.amountIndex >= 0 && mapping.idIndex >= 0);
    final prepared = PreparedTransaction(
      id: id,
      amountCentsSigned: amountCents,
      category: category,
      description: description,
      date: date,
      type: type,
      notes: notesRaw,
      tags: (cell(mapping.tagsIndex) ?? '')
          .split(',')
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toSet()
          .toList(),
      isDeleted: isDeleted,
      canonicalIdUpdate: canonicalIdUpdate,
      preserveSignedAmount: preserveSigned,
      fingerprint: fingerprint,
      accountId: accountId,
      transferAccountId:
          transferAccountId.isEmpty ? null : transferAccountId,
    );

    return ImportRowResult(
      rowIndex: rowIndex,
      rawRow: row,
      status: status,
      prepared: prepared,
      errors: errs,
      duplicateOf: duplicateOf,
      canInclude: status != ImportRowStatus.error &&
          status != ImportRowStatus.ignored,
      duplicateKind: duplicateKind,
      duplicateReason: duplicateReason,
      duplicateScore: duplicateScore,
      warnings: warnings,
    );
  }

  static String _normalizeForFp(String s) {
    return s.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  static String _deterministicId(String fp, int rowIndex, {String salt = ''}) {
    final bytes = utf8.encode('$fp|$rowIndex|$salt');
    final h = sha256.convert(bytes).toString().substring(0, 24);
    return 'imp_$h';
  }

  /// Crée une transaction à partir d'une ligne CSV (compat tests existants).
  static Transaction csvToTransaction(
    List<dynamic> row,
    List<String> headers,
    int rowIndex,
  ) {
    final norm = headers.map(normalizeHeader).toList();
    final labelIdx = _findAny(norm, const [
      'libellé',
      'libelle',
      'label',
      'description',
    ]);
    final amountIdx = _findAny(norm, const ['montant', 'amount']);
    final dateIdx = _findAny(norm, const ['date']);
    final categoryIdx = _findAny(norm, const [
      'catégorie',
      'categorie',
      'category',
    ]);

    final label = labelIdx >= 0 && row.length > labelIdx
        ? row[labelIdx].toString()
        : '';

    int amountCents = 0;
    if (amountIdx >= 0 && row.length > amountIdx) {
      amountCents = parseAmountToCents(row[amountIdx]);
    }

    DateTime? bookingDate;
    if (dateIdx >= 0 && row.length > dateIdx) {
      bookingDate = parseFrenchDate(row[dateIdx]) ?? DateTime.now();
    } else {
      bookingDate = DateTime.now();
    }

    String category = 'Non classée';
    if (categoryIdx >= 0 && row.length > categoryIdx) {
      final cat = row[categoryIdx].toString().trim();
      if (cat.isNotEmpty) category = cat;
    }

    final isNegative = amountCents < 0;
    final type = isNegative ? TransactionType.expense : TransactionType.income;
    final absAmount = (amountCents.abs()) / 100.0;

    final id =
        'import_${bookingDate.year}${bookingDate.month}${bookingDate.day}_${rowIndex}_${amountCents.abs()}';

    return Transaction(
      id: id,
      amount: absAmount,
      category: category,
      description: label.isNotEmpty ? label : 'Ligne ${rowIndex + 1}',
      date: bookingDate,
      type: type,
      isDeleted: false,
    );
  }

  static int _findAny(List<String> normHeaders, List<String> candidates) {
    for (final c in candidates) {
      final i = normHeaders.indexOf(c);
      if (i >= 0) return i;
    }
    return -1;
  }

  /// Calcule l'empreinte canonique d'une transaction.
  ///
  /// Les montants sont toujours exprimés en centiers entiers signés : aucun
  /// passage par `double` ne doit intervenir dans une comparaison financière.
  static String fingerprintFor({
    required DateTime date,
    required int amountCents,
    required String description,
    String? category,
    bool includeCategory = false,
  }) {
    final cents = amountCents;
    final dateIso =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final normLabel = _normalizeForFp(description);
    final normCat = includeCategory && category != null
        ? _normalizeForFp(category)
        : '';
    return 'fp|$dateIso|$cents|$normLabel|$normCat';
  }
}

class _DuplicateRef {
  final ExistingTransactionRef ref;
  final bool existing;

  const _DuplicateRef(this.ref, {required this.existing});
}

class _DuplicateMatch {
  final String id;
  final bool existing;
  final String reason;
  final double score;

  const _DuplicateMatch({
    required this.id,
    required this.existing,
    required this.reason,
    this.score = 1,
  });
}

/// Index mémoire de déduplication : exact par empreinte, rapproché par
/// montant/date/libellé. Aucun index n'est persisté.
class _DuplicateIndex {
  final Map<String, _DuplicateRef> _byFingerprint = {};
  final Map<int, List<_DuplicateRef>> _byAmount = {};

  void add(ExistingTransactionRef ref, {required bool existing}) {
    final entry = _DuplicateRef(ref, existing: existing);
    final fp = ImportService.fingerprintFor(
      date: ref.date,
      amountCents: ref.amountCentsSigned,
      description: ref.description,
    );
    _byFingerprint.putIfAbsent(fp, () => entry);
    _byAmount.putIfAbsent(ref.amountCentsSigned, () => []).add(entry);
  }

  _DuplicateMatch? findExact(String fingerprint) {
    final match = _byFingerprint[fingerprint];
    if (match == null) return null;
    return _DuplicateMatch(
      id: match.ref.id,
      existing: match.existing,
      reason: 'Même date, montant et libellé',
    );
  }

  _DuplicateMatch? findSuspicious({
    required DateTime date,
    required int amountCentsSigned,
    required String description,
  }) {
    final candidates = <_DuplicateRef>[
      ...?_byAmount[amountCentsSigned],
      if (amountCentsSigned != amountCentsSigned.abs())
        ...?_byAmount[amountCentsSigned.abs()],
      if (amountCentsSigned.abs() != amountCentsSigned)
        ...?_byAmount[-amountCentsSigned.abs()],
    ];
    _DuplicateMatch? best;
    final seen = <String>{};
    for (final candidate in candidates) {
      if (!seen.add(candidate.ref.id)) continue;
      final days = date
          .difference(DateTime(
            candidate.ref.date.year,
            candidate.ref.date.month,
            candidate.ref.date.day,
          ))
          .inDays
          .abs();
      if (days > 5) continue;
      final similarity = _descriptionSimilarity(
        description,
        candidate.ref.description,
      );
      double? score;
      String? reason;
      if (days == 0 && similarity >= 0.99) {
        score = 1;
        reason = 'Même date et montant, libellé identique';
      } else if (similarity >= 0.7) {
        score = 0.85;
        reason = 'Montant identique, date proche, libellé similaire';
      } else if (days <= 1 && similarity >= 0.35) {
        score = 0.72;
        reason = 'Montant identique, date très proche, libellé proche';
      } else if (days == 0) {
        score = 0.6;
        reason = 'Même date et même montant, libellé différent';
      } else if (days <= 3 && similarity >= 0.55) {
        score = 0.65;
        reason = 'Montant identique, date proche, libellé proche';
      }
      if (score == null) continue;
      if (best == null || score > best.score) {
        best = _DuplicateMatch(
          id: candidate.ref.id,
          existing: candidate.existing,
          reason: reason!,
          score: score,
        );
      }
    }
    return best;
  }

  static String _normalizeLoose(String value) {
    var out = value.toLowerCase().trim();
    const replacements = {
      'à': 'a',
      'â': 'a',
      'ä': 'a',
      'á': 'a',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'î': 'i',
      'ï': 'i',
      'í': 'i',
      'ô': 'o',
      'ö': 'o',
      'ó': 'o',
      'ù': 'u',
      'û': 'u',
      'ü': 'u',
      'ú': 'u',
      'ç': 'c',
      'ñ': 'n',
    };
    replacements.forEach((from, to) {
      out = out.replaceAll(from, to);
    });
    out = out.replaceAll(RegExp(r'[^a-z0-9 ]'), ' ');
    return out.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static double _descriptionSimilarity(String a, String b) {
    final left = _normalizeLoose(a);
    final right = _normalizeLoose(b);
    if (left.isEmpty || right.isEmpty) return 0;
    if (left == right) return 1;
    if (left.length >= 4 &&
        right.length >= 4 &&
        (left.contains(right) || right.contains(left))) {
      return 0.86;
    }
    final leftTokens = left.split(' ').where((t) => t.length > 1).toSet();
    final rightTokens = right.split(' ').where((t) => t.length > 1).toSet();
    if (leftTokens.isEmpty || rightTokens.isEmpty) return 0;
    final intersection = leftTokens.intersection(rightTokens).length;
    final union = leftTokens.union(rightTokens).length;
    final jaccard = intersection / union;
    final distance = _levenshtein(left, right);
    final ratio = 1 - distance / (left.length > right.length
        ? left.length
        : right.length);
    return jaccard > ratio ? jaccard : ratio;
  }

  static int _levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    var previous = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 0; i < a.length; i++) {
      final current = List<int>.filled(b.length + 1, 0);
      current[0] = i + 1;
      for (var j = 0; j < b.length; j++) {
        final cost = a.codeUnitAt(i) == b.codeUnitAt(j) ? 0 : 1;
        final insertion = current[j] + 1;
        final deletion = previous[j + 1] + 1;
        final substitution = previous[j] + cost;
        current[j + 1] = insertion < deletion
            ? (insertion < substitution ? insertion : substitution)
            : (deletion < substitution ? deletion : substitution);
      }
      previous = current;
    }
    return previous[b.length];
  }
}
