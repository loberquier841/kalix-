/// Carte bancaire rattachée à un compte ou à un établissement.
///
/// Les données sensibles (titulaire, derniers chiffres) sont chiffrées au
/// repos par la couche SQLite. Le numéro complet n'est jamais demandé ni
/// stocké : seuls les quatre derniers chiffres sont conservés.
library;

enum BankCardType {
  visa('Visa'),
  mastercard('Mastercard'),
  amex('American Express'),
  cb('CB'),
  other('Autre');

  const BankCardType(this.label);
  final String label;

  static BankCardType fromName(String? value) {
    return BankCardType.values.firstWhere(
      (type) => type.name == value,
      orElse: () => BankCardType.other,
    );
  }
}

class BankCard {
  final String id;
  final String? institutionId;
  final String? accountId;

  /// Nom du titulaire (chiffré au repos).
  final String holderName;

  /// Quatre derniers chiffres (chiffrés au repos).
  final String last4;

  final BankCardType cardType;
  final int? expiryMonth;
  final int? expiryYear;
  final bool isActive;
  final bool isDeleted;
  final DateTime createdAt;
  final DateTime updatedAt;

  const BankCard({
    required this.id,
    this.institutionId,
    this.accountId,
    this.holderName = '',
    this.last4 = '',
    this.cardType = BankCardType.other,
    this.expiryMonth,
    this.expiryYear,
    this.isActive = true,
    this.isDeleted = false,
    required this.createdAt,
    required this.updatedAt,
  });

  String get displayName {
    final holder = holderName.trim();
    if (holder.isEmpty && last4.isEmpty) return 'Carte';
    final suffix = last4.isEmpty ? '' : '••${last4.replaceAll(' ', '')}';
    return [if (holder.isNotEmpty) holder, if (suffix.isNotEmpty) suffix]
        .join(' ');
  }

  bool get isExpired {
    final month = expiryMonth;
    final year = expiryYear;
    if (month == null || year == null) return false;
    final now = DateTime.now();
    final endOfExpiry = DateTime(year, month + 1, 0, 23, 59, 59);
    return endOfExpiry.isBefore(now);
  }

  BankCard copyWith({
    String? institutionId,
    String? accountId,
    String? holderName,
    String? last4,
    BankCardType? cardType,
    int? expiryMonth,
    int? expiryYear,
    bool? isActive,
    bool? isDeleted,
    DateTime? updatedAt,
  }) {
    return BankCard(
      id: id,
      institutionId: institutionId ?? this.institutionId,
      accountId: accountId ?? this.accountId,
      holderName: holderName ?? this.holderName,
      last4: last4 ?? this.last4,
      cardType: cardType ?? this.cardType,
      expiryMonth: expiryMonth ?? this.expiryMonth,
      expiryYear: expiryYear ?? this.expiryYear,
      isActive: isActive ?? this.isActive,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'institutionId': institutionId,
        'accountId': accountId,
        'holderName': holderName,
        'last4': last4,
        'cardType': cardType.name,
        'expiryMonth': expiryMonth,
        'expiryYear': expiryYear,
        'isActive': isActive,
        'isDeleted': isDeleted,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory BankCard.fromJson(Map<String, dynamic> json) {
    final created = DateTime.tryParse('${json['createdAt'] ?? ''}') ??
        DateTime.now().toUtc();
    return BankCard(
      id: '${json['id'] ?? ''}',
      institutionId: json['institutionId'] as String?,
      accountId: json['accountId'] as String?,
      holderName: '${json['holderName'] ?? ''}',
      last4: '${json['last4'] ?? ''}',
      cardType: BankCardType.fromName(json['cardType'] as String?),
      expiryMonth: (json['expiryMonth'] as num?)?.toInt(),
      expiryYear: (json['expiryYear'] as num?)?.toInt(),
      isActive: json['isActive'] != false,
      isDeleted: json['isDeleted'] == true,
      createdAt: created,
      updatedAt: DateTime.tryParse('${json['updatedAt'] ?? ''}') ?? created,
    );
  }
}
