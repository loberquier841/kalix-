import 'dart:convert';

import 'money.dart';

enum TransactionType {
  income,
  expense,
  transfer,
  refund,
}

class Transaction {
  final String id;

  /// Montant canonique en centimes entiers. C'est la seule valeur qui doit
  /// être stockée ou utilisée pour un calcul financier.
  final int amountCents;

  final String category;
  final String description;
  final DateTime date;
  final TransactionType type;

  /// Compte source (ou compte unique pour un revenu/dépense).
  final String accountId;

  /// Compte destinataire lorsque [type] vaut [TransactionType.transfer].
  final String? transferAccountId;

  /// Rapprochement bancaire : la ligne a été vérifiée avec le relevé réel.
  final bool isReconciled;

  /// Note libre associée à la transaction (facture, référence, commentaire).
  final String notes;

  /// Étiquettes libres (en plus de la catégorie), ex. « vacances », « pro ».
  /// KALIX-F06401–06450.
  final List<String> tags;

  /// Identifiant de la dépense que ce remboursement rembourse, s'il a été créé
  /// depuis elle. Sert à plafonner le cumul des remboursements.
  final String? refundOf;

  /// Suppression logique : la ligne est conservée en base afin qu'aucune
  /// donnée financière ne soit définitivement perdue.
  final bool isDeleted;

  Transaction({
    required this.id,
    int? amountCents,
    double? amount,
    required this.category,
    required this.description,
    required this.date,
    required this.type,
    this.accountId = 'default',
    this.transferAccountId,
    this.isReconciled = false,
    this.notes = '',
    this.isDeleted = false,
    List<String>? tags,
    this.refundOf,
  })  : assert(amountCents != null || amount != null,
            'Un montant en centimes ou en euros est requis'),
        amountCents = amountCents ?? Money.fromEuros(amount ?? 0).cents,
        tags = tags ?? const [];

  static List<String> tagsFromJson(Object? value) {
    var decoded = value;
    if (value is String) {
      if (value.isEmpty) return const [];
      try {
        decoded = jsonDecode(value);
      } on FormatException {
        return const [];
      }
    }
    if (decoded is! List) return const [];
    return decoded.whereType<String>().toList();
  }

  /// Montant en euros, uniquement pour l'affichage et les API historiques.
  double get amount => amountCents / 100.0;

  /// Représentation monétaire sûre (entiers).
  Money get money => Money.fromCents(amountCents);

  Transaction copyWith({
    int? amountCents,
    double? amount,
    String? category,
    String? description,
    DateTime? date,
    TransactionType? type,
    String? accountId,
    String? transferAccountId,
    bool clearTransferAccount = false,
    bool? isReconciled,
    String? notes,
    bool? isDeleted,
    List<String>? tags,
  }) {
    return Transaction(
      id: id,
      amountCents: amountCents ??
          (amount == null ? this.amountCents : Money.fromEuros(amount).cents),
      category: category ?? this.category,
      description: description ?? this.description,
      date: date ?? this.date,
      type: type ?? this.type,
      accountId: accountId ?? this.accountId,
      transferAccountId: clearTransferAccount
          ? null
          : transferAccountId ?? this.transferAccountId,
      isReconciled: isReconciled ?? this.isReconciled,
      notes: notes ?? this.notes,
      isDeleted: isDeleted ?? this.isDeleted,
      tags: tags ?? this.tags,
      refundOf: refundOf,
    );
  }
}
