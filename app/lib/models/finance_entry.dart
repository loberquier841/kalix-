/// Entrées déclaratives Finance 360 (LOT 12) — comptes/actifs/passifs manuels.
/// Montants en centimes entiers (int) pour éviter les flottants monétaires.
/// Données locales ; libellés/notes sensibles chiffrés en base via service.
import 'loan_terms.dart';

enum FinanceEntryKind { account, asset, liability }

class FinanceEntry {
  final String id;
  final FinanceEntryKind kind;
  final String subtype; // ex: current, savings, cash, real_estate, loan...
  final String name;
  final String? institution;
  final String currency; // ex: EUR
  final int amountCents; // solde/valeur (actif) ou restant dû (passif)
  final int? initialAmountCents;
  final String? notes;
  final bool archived;
  final String createdAt; // ISO8601 UTC
  final String updatedAt;

  /// Paramètres du prêt, pour un passif de type prêt ou crédit.
  final LoanTerms? loan;

  /// Remboursements d'une dette ou d'une créance personnelle.
  final List<Repayment> repayments;

  /// Restant dû : montant de départ moins les remboursements.
  int get outstandingCents {
    final left = (initialAmountCents ?? amountCents) -
        repayments.fold(0, (sum, r) => sum + r.cents);
    return left < 0 ? 0 : left.toInt();
  }

  bool get tracksRepayments => subtype == 'debt' || subtype == 'receivable';

  const FinanceEntry({
    required this.id,
    required this.kind,
    required this.subtype,
    required this.name,
    this.institution,
    this.currency = 'EUR',
    required this.amountCents,
    this.initialAmountCents,
    this.notes,
    this.archived = false,
    required this.createdAt,
    required this.updatedAt,
    this.loan,
    this.repayments = const [],
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'kind': kind.name,
        'subtype': subtype,
        'name': name,
        'institution': institution,
        'currency': currency,
        'amountCents': amountCents,
        'initialAmountCents': initialAmountCents,
        'notes': notes,
        'archived': archived,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        if (loan != null) 'loan': loan!.toJson(),
        if (repayments.isNotEmpty)
          'repayments': [for (final r in repayments) r.toJson()],
      };

  factory FinanceEntry.fromJson(Map<String, dynamic> json) => FinanceEntry(
        id: (json['id'] as String?) ?? '',
        kind: FinanceEntryKind.values.firstWhere(
          (kind) => kind.name == json['kind'],
          orElse: () => FinanceEntryKind.account,
        ),
        subtype: (json['subtype'] as String?) ?? 'other',
        name: (json['name'] as String?) ?? 'Sans nom',
        institution: json['institution'] as String?,
        currency: (json['currency'] as String?) ?? 'EUR',
        amountCents: (json['amountCents'] as num?)?.round() ?? 0,
        initialAmountCents: (json['initialAmountCents'] as num?)?.round(),
        notes: json['notes'] as String?,
        archived: (json['archived'] as bool?) ?? false,
        createdAt: (json['createdAt'] as String?) ?? '',
        updatedAt: (json['updatedAt'] as String?) ?? '',
        loan: LoanTerms.fromJson(json['loan']),
        repayments: Repayment.listFrom(json['repayments']),
      );

  FinanceEntry copyWith({
    String? name,
    String? subtype,
    String? institution,
    String? currency,
    int? amountCents,
    int? initialAmountCents,
    String? notes,
    bool? archived,
    String? updatedAt,
    LoanTerms? loan,
    List<Repayment>? repayments,
  }) => FinanceEntry(
        id: id,
        kind: kind,
        subtype: subtype ?? this.subtype,
        name: name ?? this.name,
        institution: institution ?? this.institution,
        currency: currency ?? this.currency,
        amountCents: amountCents ?? this.amountCents,
        initialAmountCents: initialAmountCents ?? this.initialAmountCents,
        notes: notes ?? this.notes,
        archived: archived ?? this.archived,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        loan: loan ?? this.loan,
        repayments: repayments ?? this.repayments,
      );
}

class Repayment {
  final DateTime date;
  final int cents;

  const Repayment(this.date, this.cents);

  Map<String, dynamic> toJson() =>
      {'date': date.toIso8601String(), 'cents': cents};

  static List<Repayment> listFrom(Object? json) => [
        for (final e in json is List ? json : const [])
          if (e is Map && DateTime.tryParse('${e['date']}') != null)
            Repayment(DateTime.parse('${e['date']}'),
                (e['cents'] as num?)?.toInt() ?? 0),
      ];
}
