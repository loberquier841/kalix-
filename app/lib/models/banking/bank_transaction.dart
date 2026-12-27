import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../transaction.dart' as model;

/// Nature d'une opération bancaire de relevé.
///
/// C'est une information plus fine que le type comptable TENΛ : une carte
/// bancaire, un prélèvement ou des frais peuvent tous deux être comptabilisés
/// comme des dépenses dans les budgets, mais restent distingués dans le
/// relevé bancaire.
enum BankTransactionType {
  expense('Dépense'),
  income('Revenu'),
  transfer('Virement interne'),
  bankFee('Frais bancaires'),
  directDebit('Prélèvement'),
  cardPayment('Paiement par carte'),
  refund('Remboursement');

  const BankTransactionType(this.label);
  final String label;

  static BankTransactionType fromName(String? value) {
    return BankTransactionType.values.firstWhere(
      (type) => type.name == value,
      orElse: () => BankTransactionType.expense,
    );
  }

  /// Type comptable utilisé lors de la promotion vers une transaction TENΛ.
  model.TransactionType get budgetType {
    switch (this) {
      case BankTransactionType.income:
      case BankTransactionType.refund:
        return model.TransactionType.income;
      case BankTransactionType.transfer:
        return model.TransactionType.transfer;
      case BankTransactionType.expense:
      case BankTransactionType.bankFee:
      case BankTransactionType.directDebit:
      case BankTransactionType.cardPayment:
        return model.TransactionType.expense;
    }
  }
}

/// État d'avancement d'une ligne de relevé.
enum BankTransactionStatus {
  pending('En attente'),
  cleared('Pointée'),
  reconciled('Rapprochée'),
  cancelled('Annulée');

  const BankTransactionStatus(this.label);
  final String label;

  static BankTransactionStatus fromName(String? value) {
    return BankTransactionStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => BankTransactionStatus.pending,
    );
  }
}

/// Origine de la donnée.
enum BankTransactionSource {
  manual('Saisie manuelle'),
  csv('Import CSV'),
  ofx('Import OFX'),
  qif('Import QIF'),
  camt('Import CAMT.053'),
  xlsx('Import Excel'),
  provider('Import via fournisseur');

  const BankTransactionSource(this.label);
  final String label;

  static BankTransactionSource fromName(String? value) {
    return BankTransactionSource.values.firstWhere(
      (source) => source.name == value,
      orElse: () => BankTransactionSource.manual,
    );
  }
}

/// Opération bancaire brute issue d'un relevé ou d'une saisie manuelle.
///
/// Le montant est **signé**, en centimes entiers : négatif pour une dépense,
/// positif pour un revenu. Les montants ne sont jamais des flottants.
///
/// Une opération bancaire reste distincte d'une transaction TENΛ : elle peut
/// être rapprochée puis promue en transaction budgétaire sans jamais être
/// comptée deux fois (le champ [linkedTransactionId] materialise le lien).
class BankTransaction {
  final String id;

  /// Compte bancaire local concerné.
  final String accountId;

  final String? institutionId;

  /// Date de l'opération (date du relevé).
  final DateTime transactionDate;

  /// Date de valeur / comptabilisation si le relevé la fournit.
  final DateTime? bookingDate;

  /// Montant signé en centimes.
  final int amountCents;

  final String currency;

  /// Libellé normalisé affiché à l'utilisateur.
  final String label;

  /// Libellé tel que présent dans le fichier importé (inchangé).
  final String? originalLabel;

  /// Catégorie proposée ou confirmée (non catégorisée = « Non classée »).
  final String category;

  final BankTransactionType type;
  final BankTransactionStatus status;
  final BankTransactionSource source;

  final String notes;

  /// Référence technique du relevé (numéro de transaction, FITID…).
  final String? reference;

  /// Transaction TENΛ rattachée après rapprochement.
  final String? linkedTransactionId;

  /// Empreinte locale utilisée pour la détection de doublons.
  final String fingerprint;

  final bool isDeleted;
  final DateTime createdAt;
  final DateTime updatedAt;

  const BankTransaction({
    required this.id,
    required this.accountId,
    this.institutionId,
    required this.transactionDate,
    this.bookingDate,
    required this.amountCents,
    this.currency = 'EUR',
    required this.label,
    this.originalLabel,
    this.category = 'Non classée',
    this.type = BankTransactionType.expense,
    this.status = BankTransactionStatus.pending,
    this.source = BankTransactionSource.manual,
    this.notes = '',
    this.reference,
    this.linkedTransactionId,
    this.fingerprint = '',
    this.isDeleted = false,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isExpense => amountCents < 0;
  bool get isIncome => amountCents > 0;
  int get absoluteAmountCents => amountCents.abs();
  bool get isReconciled => status == BankTransactionStatus.reconciled;

  /// Montant en euros, uniquement pour l'affichage et l'appariement.
  double get amountEuros => amountCents / 100.0;

  BankTransaction copyWith({
    String? accountId,
    String? institutionId,
    DateTime? transactionDate,
    DateTime? bookingDate,
    int? amountCents,
    String? currency,
    String? label,
    String? originalLabel,
    String? category,
    BankTransactionType? type,
    BankTransactionStatus? status,
    BankTransactionSource? source,
    String? notes,
    String? reference,
    String? linkedTransactionId,
    String? fingerprint,
    bool? isDeleted,
    DateTime? updatedAt,
  }) {
    return BankTransaction(
      id: id,
      accountId: accountId ?? this.accountId,
      institutionId: institutionId ?? this.institutionId,
      transactionDate: transactionDate ?? this.transactionDate,
      bookingDate: bookingDate ?? this.bookingDate,
      amountCents: amountCents ?? this.amountCents,
      currency: currency ?? this.currency,
      label: label ?? this.label,
      originalLabel: originalLabel ?? this.originalLabel,
      category: category ?? this.category,
      type: type ?? this.type,
      status: status ?? this.status,
      source: source ?? this.source,
      notes: notes ?? this.notes,
      reference: reference ?? this.reference,
      linkedTransactionId: linkedTransactionId ?? this.linkedTransactionId,
      fingerprint: fingerprint ?? this.fingerprint,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Empreinte stable d'une opération, utilisée pour :
  /// - détecter les doublons dans un même relevé ;
  /// - retrouver un doublon déjà importé sur le compte ;
  /// - suggérer un rapprochement avec une transaction TENΛ existante.
  ///
  /// La date est volontairement exclue de la variante « souple » ([soft])
  /// afin qu'un même achat récurrent ne soit pas bloqué par un écart d'un jour.
  static String computeFingerprint({
    required DateTime date,
    required int amountCents,
    required String label,
    bool includeDate = true,
  }) {
    final norm =
        label.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
    // Le libellé est haché : l'empreinte stockée en base ne doit jamais
    // exposer un libellé bancaire en clair.
    final labelHash = sha256.convert(utf8.encode(norm)).toString();
    final datePart = includeDate
        ? '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}'
        : '';
    return 'bt|$datePart|$amountCents|$labelHash';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'accountId': accountId,
        'institutionId': institutionId,
        'transactionDate': transactionDate.toIso8601String(),
        'bookingDate': bookingDate?.toIso8601String(),
        'amountCents': amountCents,
        'currency': currency,
        'label': label,
        'originalLabel': originalLabel,
        'category': category,
        'type': type.name,
        'status': status.name,
        'source': source.name,
        'notes': notes,
        'reference': reference,
        'linkedTransactionId': linkedTransactionId,
        'fingerprint': fingerprint,
        'isDeleted': isDeleted,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory BankTransaction.fromJson(Map<String, dynamic> json) {
    final created = DateTime.tryParse('${json['createdAt'] ?? ''}') ??
        DateTime.now().toUtc();
    return BankTransaction(
      id: '${json['id'] ?? ''}',
      accountId: '${json['accountId'] ?? 'default'}',
      institutionId: json['institutionId'] as String?,
      transactionDate:
          DateTime.tryParse('${json['transactionDate'] ?? ''}') ?? created,
      bookingDate: json['bookingDate'] == null
          ? null
          : DateTime.tryParse(json['bookingDate'] as String),
      amountCents: (json['amountCents'] as num?)?.toInt() ?? 0,
      currency: '${json['currency'] ?? 'EUR'}',
      label: '${json['label'] ?? ''}',
      originalLabel: json['originalLabel'] as String?,
      category: '${json['category'] ?? 'Non classée'}',
      type: BankTransactionType.fromName(json['type'] as String?),
      status: BankTransactionStatus.fromName(json['status'] as String?),
      source: BankTransactionSource.fromName(json['source'] as String?),
      notes: '${json['notes'] ?? ''}',
      reference: json['reference'] as String?,
      linkedTransactionId: json['linkedTransactionId'] as String?,
      fingerprint: '${json['fingerprint'] ?? ''}',
      isDeleted: json['isDeleted'] == true,
      createdAt: created,
      updatedAt: DateTime.tryParse('${json['updatedAt'] ?? ''}') ?? created,
    );
  }
}
