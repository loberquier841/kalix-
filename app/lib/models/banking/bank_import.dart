/// Formats de relevés supportés par l'import bancaire local.
enum BankImportFormat {
  csv('CSV'),
  ofx('OFX'),
  qif('QIF'),
  camt053('CAMT.053'),
  xlsx('Excel (.xlsx)'),
  unknown('Inconnu');

  const BankImportFormat(this.label);
  final String label;

  static BankImportFormat fromName(String? value) {
    return BankImportFormat.values.firstWhere(
      (format) => format.name == value,
      orElse: () => BankImportFormat.unknown,
    );
  }

  /// Extensions de fichier associées (détection initiale).
  List<String> get extensions {
    switch (this) {
      case BankImportFormat.csv:
        return const ['csv', 'txt'];
      case BankImportFormat.ofx:
        return const ['ofx', 'qfx'];
      case BankImportFormat.qif:
        return const ['qif'];
      case BankImportFormat.camt053:
        return const ['xml'];
      case BankImportFormat.xlsx:
        return const ['xlsx'];
      case BankImportFormat.unknown:
        return const [];
    }
  }
}

/// Cycle de vie d'un import de relevé.
enum BankImportStatus {
  previewed('Prévisualisé'),
  completed('Importé'),
  failed('Échoué'),
  undone('Annulé');

  const BankImportStatus(this.label);
  final String label;

  static BankImportStatus fromName(String? value) {
    return BankImportStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => BankImportStatus.previewed,
    );
  }

  bool get canUndo => this == BankImportStatus.completed;
}

/// Trace d'un import de relevé, conservée pour l'historique et l'annulation.
///
/// Les identifiants des opérations créées sont mémorisés : l'annulation
/// supprime ces seules lignes, jamais les données saisies manuellement.
class BankImportRecord {
  final String id;
  final String fileName;
  final BankImportFormat format;
  final String accountId;
  final String? institutionId;
  final BankImportStatus status;

  final int totalRows;
  final int readyRows;
  final int importedRows;
  final int duplicateRows;
  final int errorRows;
  final int skippedRows;

  /// Identifiants des opérations créées (JSON array de chaînes).
  final List<String> transactionIds;

  /// Empreinte SHA-256 du contenu du fichier, sans le contenu lui-même.
  final String? payloadSha256;

  /// Erreur lisible si l'import a échoué ; ne contient jamais de secret.
  final String? errorMessage;

  final DateTime createdAt;
  final DateTime? completedAt;
  final DateTime? undoneAt;

  const BankImportRecord({
    required this.id,
    required this.fileName,
    required this.format,
    required this.accountId,
    this.institutionId,
    this.status = BankImportStatus.previewed,
    this.totalRows = 0,
    this.readyRows = 0,
    this.importedRows = 0,
    this.duplicateRows = 0,
    this.errorRows = 0,
    this.skippedRows = 0,
    this.transactionIds = const [],
    this.payloadSha256,
    this.errorMessage,
    required this.createdAt,
    this.completedAt,
    this.undoneAt,
  });

  BankImportRecord copyWith({
    BankImportStatus? status,
    int? totalRows,
    int? readyRows,
    int? importedRows,
    int? duplicateRows,
    int? errorRows,
    int? skippedRows,
    List<String>? transactionIds,
    String? payloadSha256,
    String? errorMessage,
    DateTime? completedAt,
    DateTime? undoneAt,
  }) {
    return BankImportRecord(
      id: id,
      fileName: fileName,
      format: format,
      accountId: accountId,
      institutionId: institutionId,
      status: status ?? this.status,
      totalRows: totalRows ?? this.totalRows,
      readyRows: readyRows ?? this.readyRows,
      importedRows: importedRows ?? this.importedRows,
      duplicateRows: duplicateRows ?? this.duplicateRows,
      errorRows: errorRows ?? this.errorRows,
      skippedRows: skippedRows ?? this.skippedRows,
      transactionIds: transactionIds ?? this.transactionIds,
      payloadSha256: payloadSha256 ?? this.payloadSha256,
      errorMessage: errorMessage ?? this.errorMessage,
      createdAt: createdAt,
      completedAt: completedAt ?? this.completedAt,
      undoneAt: undoneAt ?? this.undoneAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'fileName': fileName,
        'format': format.name,
        'accountId': accountId,
        'institutionId': institutionId,
        'status': status.name,
        'totalRows': totalRows,
        'readyRows': readyRows,
        'importedRows': importedRows,
        'duplicateRows': duplicateRows,
        'errorRows': errorRows,
        'skippedRows': skippedRows,
        'transactionIds': transactionIds,
        'payloadSha256': payloadSha256,
        'errorMessage': errorMessage,
        'createdAt': createdAt.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
        'undoneAt': undoneAt?.toIso8601String(),
      };

  factory BankImportRecord.fromJson(Map<String, dynamic> json) {
    final created = DateTime.tryParse('${json['createdAt'] ?? ''}') ??
        DateTime.now().toUtc();
    return BankImportRecord(
      id: '${json['id'] ?? ''}',
      fileName: '${json['fileName'] ?? ''}',
      format: BankImportFormat.fromName(json['format'] as String?),
      accountId: '${json['accountId'] ?? 'default'}',
      institutionId: json['institutionId'] as String?,
      status: BankImportStatus.fromName(json['status'] as String?),
      totalRows: (json['totalRows'] as num?)?.toInt() ?? 0,
      readyRows: (json['readyRows'] as num?)?.toInt() ?? 0,
      importedRows: (json['importedRows'] as num?)?.toInt() ?? 0,
      duplicateRows: (json['duplicateRows'] as num?)?.toInt() ?? 0,
      errorRows: (json['errorRows'] as num?)?.toInt() ?? 0,
      skippedRows: (json['skippedRows'] as num?)?.toInt() ?? 0,
      transactionIds: (json['transactionIds'] as List? ?? const [])
          .map((e) => e.toString())
          .toList(),
      payloadSha256: json['payloadSha256'] as String?,
      errorMessage: json['errorMessage'] as String?,
      createdAt: created,
      completedAt: json['completedAt'] == null
          ? null
          : DateTime.tryParse(json['completedAt'] as String),
      undoneAt: json['undoneAt'] == null
          ? null
          : DateTime.tryParse(json['undoneAt'] as String),
    );
  }
}
