import 'dart:convert';
import 'dart:typed_data';
import 'dart:io' show File;

import 'package:file_selector/file_selector.dart';

import 'import_service.dart';
import 'xlsx_import_service.dart';

/// Formats réellement acceptés par l'assistant d'import.
enum ImportFileFormat { csv, xlsx, json, ofx, qif, camt053 }

/// Erreur de sélection/lecture de fichier, avec un code stable.
class ImportFileException implements Exception {
  final String code;
  final String message;

  const ImportFileException(this.code, this.message);

  @override
  String toString() => message;
}

/// Fichier local sélectionné pour un import, sans aucune interprétation.
class ImportFileData {
  final String name;
  final List<int> bytes;

  const ImportFileData({required this.name, required this.bytes});

  bool get isXlsx =>
      name.toLowerCase().endsWith('.xlsx') ||
      (bytes.length >= 4 && bytes[0] == 0x50 && bytes[1] == 0x4b);

  bool get isJson {
    if (name.toLowerCase().endsWith('.json')) return true;
    for (final byte in bytes.take(64)) {
      if (byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D) {
        continue;
      }
      return byte == 0x7B; // {
    }
    return false;
  }

  /// Détection par nom, puis par signature de contenu. Aucun contenu n'est
  /// interprété ici : seule l'enveloppe est reconnue.
  ImportFileFormat get format {
    final lower = name.toLowerCase();
    if (lower.endsWith('.xlsx') || isXlsx) return ImportFileFormat.xlsx;
    if (lower.endsWith('.json') || isJson) return ImportFileFormat.json;
    if (lower.endsWith('.ofx') || lower.endsWith('.qfx')) {
      return ImportFileFormat.ofx;
    }
    if (lower.endsWith('.qif')) return ImportFileFormat.qif;
    if (lower.endsWith('.xml')) return ImportFileFormat.camt053;
    if (lower.endsWith('.csv') || lower.endsWith('.txt')) {
      return ImportFileFormat.csv;
    }
    // Signature textuelle minimale pour les fichiers sans extension fiable.
    final sample = CsvFileService.decodeCsvBytes(bytes.take(4096).toList());
    if (sample.contains('<OFX>') || sample.contains('<STMTTRN>')) {
      return ImportFileFormat.ofx;
    }
    if (sample.contains('<BkToCstmrStmt') || sample.contains('camt.053')) {
      return ImportFileFormat.camt053;
    }
    if (sample.contains('!Type:')) return ImportFileFormat.qif;
    return ImportFileFormat.csv;
  }

  String get formatLabel {
    switch (format) {
      case ImportFileFormat.csv:
        return 'CSV / texte délimité';
      case ImportFileFormat.xlsx:
        return 'Classeur XLSX';
      case ImportFileFormat.json:
        return 'Export KALIX JSON';
      case ImportFileFormat.ofx:
        return 'Relevé OFX/QFX';
      case ImportFileFormat.qif:
        return 'Relevé QIF';
      case ImportFileFormat.camt053:
        return 'Relevé CAMT.053';
    }
  }

  @override
  String toString() => name;
}

/// Contenu converti et origine exacte, à afficher dans l'assistant.
class ImportConversion {
  final String csvText;
  final String sourceLabel;
  final ImportFileFormat format;

  const ImportConversion({
    required this.csvText,
    required this.sourceLabel,
    this.format = ImportFileFormat.csv,
  });
}

/// Sélection, lecture et enregistrement de fichiers CSV/XLSX.
///
/// Centralise les particularités des relevés bancaires réels :
/// - fichier UTF-8 avec ou sans BOM ;
/// - export Excel historique encodé en Windows-1252 (repli latin-1) ;
/// - nom de fichier proposé stable et horodaté.
///
/// Aucun contenu n'est envoyé sur le réseau : les fichiers restent locaux.
class CsvFileService {
  const CsvFileService._();

  static const XTypeGroup _csvTypeGroup = XTypeGroup(
    label: 'Fichiers CSV et relevés',
    extensions: <String>[
      'csv',
      'txt',
      'ofx',
      'qfx',
      'qif',
      'xml',
      'xlsx',
      'json',
    ],
    mimeTypes: <String>[
      'text/csv',
      'text/plain',
      'application/xml',
      'text/xml',
      'application/json',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    ],
    uniformTypeIdentifiers: <String>[
      'public.comma-separated-values-text',
      'public.plain-text',
      'public.json',
      'org.openxmlformats.spreadsheetml.sheet',
    ],
  );

  /// Ouvre le sélecteur de fichiers et renvoie le contenu texte.
  ///
  /// Renvoie `null` si la personne annule. Lève une exception si la
  /// plateforme ne prend pas en charge le sélecteur.
  static Future<String?> pickCsvText() async {
    final file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[_csvTypeGroup],
    );
    if (file == null) return null;

    final bytes = await file.readAsBytes();
    return decodeCsvBytes(bytes);
  }

  /// Ouvre le sélecteur et renvoie les octets bruts, pour laisser l'assistant
  /// choisir la feuille XLSX avant toute conversion.
  static Future<ImportFileData?> pickImportFile() async {
    final file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[_csvTypeGroup],
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.length > ImportService.maxImportBytes) {
      throw const ImportFileException(
        'FILE_TOO_LARGE',
        'Fichier trop volumineux (50 Mo maximum).',
      );
    }
    if (bytes.isEmpty) {
      throw const ImportFileException(
        'EMPTY_FILE',
        'Le fichier sélectionné est vide.',
      );
    }
    return ImportFileData(name: file.name, bytes: bytes);
  }

  /// Lit un fichier local sans le convertir.
  static Future<ImportFileData?> readImportFile(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      final length = await file.length();
      if (length > ImportService.maxImportBytes) {
        throw const ImportFileException(
          'FILE_TOO_LARGE',
          'Fichier trop volumineux (50 Mo maximum).',
        );
      }
      final name = path.split(RegExp(r'[\\/]')).last;
      return ImportFileData(name: name, bytes: await file.readAsBytes());
    } on ImportFileException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  /// Convertit un fichier texte ou un classeur en CSV lisible par le pipeline.
  ///
  /// Pour un XLSX multi-feuilles, [sheetPath] doit être fourni par l'interface
  /// après choix explicite : rien n'est deviné silencieusement.
  static ImportConversion decodeImportFile(
    ImportFileData file, {
    String? sheetPath,
  }) {
    final format = file.format;
    if (format == ImportFileFormat.json) {
      return ImportConversion(
        csvText: decodeCsvBytes(file.bytes),
        sourceLabel: file.name,
        format: ImportFileFormat.json,
      );
    }
    if (format != ImportFileFormat.xlsx) {
      return ImportConversion(
        csvText: decodeCsvBytes(file.bytes),
        sourceLabel: file.name,
        format: format,
      );
    }

    final sheets = XlsxImportService.listSheets(file.bytes);
    if (sheets.length > 1 && sheetPath == null) {
      throw XlsxImportException(
        'Ce classeur contient ${sheets.length} feuilles : choisissez-en une.',
      );
    }
    final conversion = XlsxImportService.convertBytesToCsv(
      file.bytes,
      sheetPath: sheetPath,
    );
    return ImportConversion(
      csvText: conversion.csvText,
      sourceLabel:
          '${file.name} — feuille « ${conversion.sheetName} » '
          '(${conversion.sheetCount} feuille(s))',
      format: ImportFileFormat.xlsx,
    );
  }

  /// Décode un fichier texte en privilégiant l'UTF-8.
  ///
  /// Le BOM UTF-8 est retiré : sans cela, la première colonne s'appellerait
  /// `\uFEFFdate` et le mapping automatique échouerait. Les BOM UTF-16 LE/BE
  /// sont reconnus (exports Excel/Windows). Si les octets ne sont pas de
  /// l'UTF-8 valide, on décode en Windows-1252 (et non latin-1 brut) pour que
  /// les guillemets typographiques, l'euro et les lettres accentuées restent
  /// lisibles.
  static String decodeCsvBytes(List<int> bytes) {
    if (bytes.isEmpty) return '';

    if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
      return _decodeUtf16(bytes.sublist(2), littleEndian: true);
    }
    if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
      return _decodeUtf16(bytes.sublist(2), littleEndian: false);
    }

    var data = bytes;
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      data = bytes.sublist(3);
    }

    try {
      return utf8.decode(data);
    } on FormatException {
      return _decodeWindows1252(data);
    }
  }

  static String _decodeUtf16(List<int> bytes, {required bool littleEndian}) {
    final codeUnits = <int>[];
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      final unit = littleEndian
          ? bytes[i] | (bytes[i + 1] << 8)
          : (bytes[i] << 8) | bytes[i + 1];
      codeUnits.add(unit);
    }
    return String.fromCharCodes(codeUnits);
  }

  static const Map<int, int> _cp1252Overrides = {
    0x80: 0x20AC,
    0x82: 0x201A,
    0x83: 0x0192,
    0x84: 0x201E,
    0x85: 0x2026,
    0x86: 0x2020,
    0x87: 0x2021,
    0x88: 0x02C6,
    0x89: 0x2030,
    0x8A: 0x0160,
    0x8B: 0x2039,
    0x8C: 0x0152,
    0x8E: 0x017D,
    0x91: 0x2018,
    0x92: 0x2019,
    0x93: 0x201C,
    0x94: 0x201D,
    0x95: 0x2022,
    0x96: 0x2013,
    0x97: 0x2014,
    0x98: 0x02DC,
    0x99: 0x2122,
    0x9A: 0x0161,
    0x9B: 0x203A,
    0x9C: 0x0153,
    0x9E: 0x017E,
    0x9F: 0x0178,
  };

  static String _decodeWindows1252(List<int> bytes) {
    final codeUnits = <int>[];
    for (final byte in bytes) {
      codeUnits.add(_cp1252Overrides[byte] ?? byte);
    }
    return String.fromCharCodes(codeUnits);
  }

  /// Enregistre [content] dans un fichier choisi par la personne.
  ///
  /// Renvoie le chemin écrit, ou `null` si la personne annule. Lève une
  /// exception si la plateforme ne propose pas de dialogue d'enregistrement.
  static const XTypeGroup _csvSaveTypeGroup = XTypeGroup(
    label: 'Fichier CSV',
    extensions: <String>['csv'],
    mimeTypes: <String>['text/csv'],
    uniformTypeIdentifiers: <String>['public.comma-separated-values-text'],
  );

  static Future<String?> saveCsvText({
    required String content,
    required String suggestedName,
  }) async {
    final location = await getSaveLocation(
      suggestedName: suggestedName,
      acceptedTypeGroups: const <XTypeGroup>[_csvSaveTypeGroup],
    );
    if (location == null) return null;

    final data = Uint8List.fromList(utf8.encode(content));
    final file = XFile.fromData(
      data,
      mimeType: 'text/csv',
      name: suggestedName,
    );
    await file.saveTo(location.path);
    return location.path;
  }

  /// Nom de fichier lisible, horodaté et sans caractère interdit.
  static String suggestedFileName(DateTime now) {
    String two(int value) => value.toString().padLeft(2, '0');

    return 'tena_transactions_'
        '${now.year}${two(now.month)}${two(now.day)}_'
        '${two(now.hour)}${two(now.minute)}.csv';
  }

  /// Lit le contenu d'un fichier CSV à partir d'un chemin donné.
  ///
  /// Utilisé pour l'ouverture de fichiers depuis le Finder (macOS) ou
  /// l'explorateur de fichiers (Windows/Linux).
  static Future<String?> readCsvText(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      return decodeCsvBytes(bytes);
    } catch (_) {
      return null;
    }
  }
}
