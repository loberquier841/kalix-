/// Journal local des opérations d'import, d'export et de sauvegarde.
///
/// Aucun fichier financier d'origine n'est conservé : seuls les métadonnées
/// utiles au diagnostic (format, nom, compteurs, erreurs synthétiques) sont
/// persistées. Les détails sont volontairement bornés et ne contiennent jamais
/// de ligne brute du fichier importé.
library;

import 'dart:convert';

enum DataOperationKind {
  import,
  export,
  backup,
  restore;

  String get label {
    switch (this) {
      case DataOperationKind.import:
        return 'Import';
      case DataOperationKind.export:
        return 'Export';
      case DataOperationKind.backup:
        return 'Sauvegarde';
      case DataOperationKind.restore:
        return 'Restauration';
    }
  }
}

enum DataOperationStatus {
  success,
  partial,
  failed,
  cancelled;

  String get label {
    switch (this) {
      case DataOperationStatus.success:
        return 'Terminé';
      case DataOperationStatus.partial:
        return 'Partiel';
      case DataOperationStatus.failed:
        return 'Échec';
      case DataOperationStatus.cancelled:
        return 'Annulé';
    }
  }
}

class DataOperation {
  final String id;
  final DataOperationKind kind;
  final DataOperationStatus status;
  final String format;
  final String fileName;
  final int totalRows;
  final int imported;
  final int updated;
  final int skipped;
  final int errors;
  final Map<String, dynamic> details;
  final DateTime createdAt;

  const DataOperation({
    required this.id,
    required this.kind,
    required this.status,
    this.format = '',
    this.fileName = '',
    this.totalRows = 0,
    this.imported = 0,
    this.updated = 0,
    this.skipped = 0,
    this.errors = 0,
    this.details = const {},
    required this.createdAt,
  });

  String get summary {
    switch (kind) {
      case DataOperationKind.import:
        return '$imported importée(s) • $updated mise(s) à jour • '
            '$skipped ignorée(s) • $errors erreur(s)';
      case DataOperationKind.export:
        return '$totalRows ligne(s) exportée(s)';
      case DataOperationKind.backup:
        return 'Sauvegarde ${status == DataOperationStatus.success ? 'créée' : 'échouée'}';
      case DataOperationKind.restore:
        return '$imported élément(s) restauré(s) • $skipped ignoré(s)';
    }
  }

  Map<String, dynamic> toRow({String userId = 'primary'}) => {
        'id': id,
        'kind': kind.name,
        'status': status.name,
        'format': format,
        'file_name': fileName,
        'total_rows': totalRows,
        'imported': imported,
        'updated': updated,
        'skipped': skipped,
        'errors': errors,
        'details': details.isEmpty ? null : _encodeDetails(details),
        'user_id': userId,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory DataOperation.fromRow(Map<String, Object?> row) {
    return DataOperation(
      id: '${row['id'] ?? ''}',
      kind: DataOperationKind.values.firstWhere(
        (value) => value.name == '${row['kind']}',
        orElse: () => DataOperationKind.import,
      ),
      status: DataOperationStatus.values.firstWhere(
        (value) => value.name == '${row['status']}',
        orElse: () => DataOperationStatus.failed,
      ),
      format: '${row['format'] ?? ''}',
      fileName: '${row['file_name'] ?? ''}',
      totalRows: (row['total_rows'] as num?)?.toInt() ?? 0,
      imported: (row['imported'] as num?)?.toInt() ?? 0,
      updated: (row['updated'] as num?)?.toInt() ?? 0,
      skipped: (row['skipped'] as num?)?.toInt() ?? 0,
      errors: (row['errors'] as num?)?.toInt() ?? 0,
      details: _decodeDetails(row['details']),
      createdAt: DateTime.tryParse('${row['created_at'] ?? ''}') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }

  static String _encodeDetails(Map<String, dynamic> details) {
    final encoded = jsonEncode(details);
    return encoded.length > 12000 ? '${encoded.substring(0, 12000)}…' : encoded;
  }

  static Map<String, dynamic> _decodeDetails(Object? raw) {
    if (raw == null) return const {};
    try {
      final decoded = jsonDecode('$raw');
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      // Un journal corrompu ne doit jamais bloquer l'écran d'historique.
    }
    return const {};
  }
}
