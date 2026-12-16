/// Comptes financiers locaux de TENΛ Budget.
///
/// Un compte représente un contenant réel (compte courant, livret, espèces,
/// carte de crédit…). Les montants sont **toujours** des centimes entiers,
/// jamais des flottants : le solde est calculé à partir du solde initial et
/// des mouvements rattachés au compte.
library;

enum AccountType {
  checking('Compte courant'),
  savings('Épargne'),
  joint('Compte joint'),
  business('Professionnel'),
  cash('Espèces'),
  creditCard('Carte de crédit'),
  investment('Investissement'),
  loan('Prêt / crédit'),
  termDeposit('Compte à terme');

  const AccountType(this.label);

  final String label;

  bool get isDebt => this == creditCard || this == loan;

  static AccountType fromName(String? value) {
    return AccountType.values.firstWhere(
      (type) => type.name == value,
      orElse: () => AccountType.checking,
    );
  }
}

class Account {
  final String id;
  final String name;
  final AccountType type;

  /// Code ISO 4217. Les conversions ne sont pas effectuées hors ligne : les
  /// totaux sont présentés par devise pour ne jamais additionner des unités
  /// différentes.
  final String currency;

  /// Solde au moment de la création du compte, en centimes entiers.
  final int initialBalanceCents;

  /// Établissement bancaire associé (référentiel local [BankInstitution]).
  final String? institutionId;

  /// IBAN, chiffré au repos. Jamais affiché en clair dans les journaux.
  final String iban;

  /// Numéro de compte / RIB, chiffré au repos.
  final String accountNumber;

  /// Identifiant du compte chez un fournisseur d'agrégation configuré.
  /// Aucune connexion n'est possible sans fournisseur configuré.
  final String? providerAccountId;

  /// Compte principal : utilisé par défaut pour les imports et saisies.
  final bool isPrimary;

  final String notes;
  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Compte à terme : date d'échéance et taux annuel en points de base
  /// (325 = 3,25 %). Purement informatifs, aucun intérêt n'est ajouté au solde.
  final DateTime? maturityDate;
  final int? interestRateBps;

  const Account({
    required this.id,
    required this.name,
    required this.type,
    this.currency = 'EUR',
    this.initialBalanceCents = 0,
    this.institutionId,
    this.iban = '',
    this.accountNumber = '',
    this.providerAccountId,
    this.isPrimary = false,
    this.notes = '',
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
    this.maturityDate,
    this.interestRateBps,
  });

  Account withTermDetails(DateTime? maturityDate, int? interestRateBps) =>
      Account(
        id: id,
        name: name,
        type: type,
        currency: currency,
        initialBalanceCents: initialBalanceCents,
        institutionId: institutionId,
        iban: iban,
        accountNumber: accountNumber,
        providerAccountId: providerAccountId,
        isPrimary: isPrimary,
        notes: notes,
        isArchived: isArchived,
        createdAt: createdAt,
        updatedAt: updatedAt,
        maturityDate: maturityDate,
        interestRateBps: interestRateBps,
      );

  bool get isDebt => type.isDebt;

  Account copyWith({
    String? name,
    AccountType? type,
    String? currency,
    int? initialBalanceCents,
    String? institutionId,
    String? iban,
    String? accountNumber,
    String? providerAccountId,
    bool? isPrimary,
    String? notes,
    bool? isArchived,
    DateTime? updatedAt,
  }) {
    return Account(
      id: id,
      name: name ?? this.name,
      type: type ?? this.type,
      currency: currency ?? this.currency,
      initialBalanceCents: initialBalanceCents ?? this.initialBalanceCents,
      institutionId: institutionId ?? this.institutionId,
      iban: iban ?? this.iban,
      accountNumber: accountNumber ?? this.accountNumber,
      providerAccountId: providerAccountId ?? this.providerAccountId,
      isPrimary: isPrimary ?? this.isPrimary,
      notes: notes ?? this.notes,
      isArchived: isArchived ?? this.isArchived,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      maturityDate: maturityDate,
      interestRateBps: interestRateBps,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'currency': currency,
        'initialBalanceCents': initialBalanceCents,
        'institutionId': institutionId,
        'iban': iban,
        'accountNumber': accountNumber,
        'providerAccountId': providerAccountId,
        'isPrimary': isPrimary,
        'notes': notes,
        'isArchived': isArchived,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        if (maturityDate != null)
          'maturityDate': maturityDate!.toIso8601String(),
        if (interestRateBps != null) 'interestRateBps': interestRateBps,
      };

  factory Account.fromJson(Map<String, dynamic> json) {
    final created = DateTime.tryParse('${json['createdAt'] ?? ''}') ??
        DateTime.now().toUtc();
    return Account(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? 'Compte'}',
      type: AccountType.fromName(json['type'] as String?),
      currency: (json['currency'] as String?)?.isNotEmpty == true
          ? json['currency'] as String
          : 'EUR',
      initialBalanceCents: (json['initialBalanceCents'] as num?)?.toInt() ?? 0,
      institutionId: json['institutionId'] as String?,
      iban: '${json['iban'] ?? ''}',
      accountNumber: '${json['accountNumber'] ?? ''}',
      providerAccountId: json['providerAccountId'] as String?,
      isPrimary: json['isPrimary'] == true,
      notes: '${json['notes'] ?? ''}',
      isArchived: json['isArchived'] == true,
      createdAt: created,
      updatedAt: DateTime.tryParse('${json['updatedAt'] ?? ''}') ?? created,
      maturityDate: DateTime.tryParse('${json['maturityDate'] ?? ''}'),
      interestRateBps: (json['interestRateBps'] as num?)?.toInt(),
    );
  }
}

/// Solde calculé d'un compte, avec les flux qui l'ont produit.
class AccountBalance {
  final Account account;
  final int balanceCents;
  final int incomeCents;
  final int expenseCents;
  final int transferInCents;
  final int transferOutCents;
  final int transactionCount;

  const AccountBalance({
    required this.account,
    required this.balanceCents,
    required this.incomeCents,
    required this.expenseCents,
    required this.transferInCents,
    required this.transferOutCents,
    required this.transactionCount,
  });
}

/// Point d'historique mensuel du solde d'un compte.
class AccountBalancePoint {
  final DateTime month;
  final int balanceCents;

  const AccountBalancePoint({required this.month, required this.balanceCents});
}
