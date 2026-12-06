/// Établissement bancaire (institution) référencé localement.
///
/// Il s'agit d'un référentiel déclaratif : le nom, le pays et le BIC sont des
/// informations publiques. Aucun identifiant de connexion, code secret ou
/// jeton d'accès n'est stocké ici.
library;

class BankInstitution {
  final String id;

  /// Nom commercial de la banque (ex. « Crédit Agricole »).
  final String name;

  /// Code pays ISO 3166-1 alpha-2 (ex. `FR`).
  final String countryCode;

  /// Code BIC/SWIFT éventuel.
  final String? bic;

  /// Identifiant du fournisseur d'agrégation associé, si connu.
  /// Aucune connexion n'est établie sans un fournisseur configuré.
  final String? providerId;

  final bool isDeleted;
  final DateTime createdAt;
  final DateTime updatedAt;

  const BankInstitution({
    required this.id,
    required this.name,
    this.countryCode = 'FR',
    this.bic,
    this.providerId,
    this.isDeleted = false,
    required this.createdAt,
    required this.updatedAt,
  });

  BankInstitution copyWith({
    String? name,
    String? countryCode,
    String? bic,
    String? providerId,
    bool? isDeleted,
    DateTime? updatedAt,
  }) {
    return BankInstitution(
      id: id,
      name: name ?? this.name,
      countryCode: countryCode ?? this.countryCode,
      bic: bic ?? this.bic,
      providerId: providerId ?? this.providerId,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'countryCode': countryCode,
        'bic': bic,
        'providerId': providerId,
        'isDeleted': isDeleted,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory BankInstitution.fromJson(Map<String, dynamic> json) {
    final created = DateTime.tryParse('${json['createdAt'] ?? ''}') ??
        DateTime.now().toUtc();
    return BankInstitution(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? 'Établissement'}',
      countryCode: '${json['countryCode'] ?? 'FR'}',
      bic: json['bic'] as String?,
      providerId: json['providerId'] as String?,
      isDeleted: json['isDeleted'] == true,
      createdAt: created,
      updatedAt: DateTime.tryParse('${json['updatedAt'] ?? ''}') ?? created,
    );
  }
}
