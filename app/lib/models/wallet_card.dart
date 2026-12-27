/// Modèle de données pour les cartes du portefeuille KALIX.
///
/// Distingue :
/// - Cartes de fidélité et de magasins (code-barres, QR code, numéro client) ;
/// - Cartes bancaires de suivi (4 derniers chiffres et titulaire, jamais de cryptogramme ni numéro complet).
library;

import 'package:flutter/foundation.dart';

enum WalletCardKind {
  loyalty, // Carte fidélité / magasin (Leclerc, Fnac, etc.)
  bankCard, // Carte bancaire de suivi
  transport, // Titre / abonnement transport
  other,
}

@immutable
class WalletCard {
  final String id;
  final String title;
  final String? merchant;
  final WalletCardKind kind;
  final String identifier; // Numéro fidélité ou masqué (ex: •••• 4242)
  final String? barcodeFormat; // EAN13, QR_CODE, CODE128
  final String? notes;
  final String colorHex;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isFavorite;

  /// Cashback noté par la personne ; KALIX ne le verse ni ne le vérifie.
  final int cashbackCents;
  final int cashbackUsedCents;
  int get cashbackLeftCents => cashbackCents - cashbackUsedCents;

  const WalletCard({
    this.cashbackCents = 0,
    this.cashbackUsedCents = 0,
    required this.id,
    required this.title,
    this.merchant,
    required this.kind,
    required this.identifier,
    this.barcodeFormat,
    this.notes,
    this.colorHex = '#D4AF37',
    required this.createdAt,
    required this.updatedAt,
    this.isFavorite = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'merchant': merchant,
        'kind': kind.name,
        'identifier': identifier,
        'barcodeFormat': barcodeFormat,
        'notes': notes,
        'colorHex': colorHex,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'isFavorite': isFavorite,
        'cashbackCents': cashbackCents,
        'cashbackUsedCents': cashbackUsedCents,
      };

  factory WalletCard.fromJson(Map<String, dynamic> json) => WalletCard(
        id: json['id'] as String,
        title: json['title'] as String,
        merchant: json['merchant'] as String?,
        kind: WalletCardKind.values.firstWhere(
          (k) => k.name == json['kind'],
          orElse: () => WalletCardKind.other,
        ),
        identifier: json['identifier'] as String? ?? '',
        barcodeFormat: json['barcodeFormat'] as String?,
        notes: json['notes'] as String?,
        colorHex: json['colorHex'] as String? ?? '#D4AF37',
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        isFavorite: json['isFavorite'] as bool? ?? false,
        cashbackCents: (json['cashbackCents'] as num?)?.toInt() ?? 0,
        cashbackUsedCents: (json['cashbackUsedCents'] as num?)?.toInt() ?? 0,
      );

  WalletCard copyWith({
    String? title,
    String? merchant,
    WalletCardKind? kind,
    String? identifier,
    String? barcodeFormat,
    String? notes,
    String? colorHex,
    DateTime? updatedAt,
    bool? isFavorite,
    int? cashbackCents,
    int? cashbackUsedCents,
  }) {
    return WalletCard(
      id: id,
      title: title ?? this.title,
      merchant: merchant ?? this.merchant,
      kind: kind ?? this.kind,
      identifier: identifier ?? this.identifier,
      barcodeFormat: barcodeFormat ?? this.barcodeFormat,
      notes: notes ?? this.notes,
      colorHex: colorHex ?? this.colorHex,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isFavorite: isFavorite ?? this.isFavorite,
      cashbackCents: cashbackCents ?? this.cashbackCents,
      cashbackUsedCents: cashbackUsedCents ?? this.cashbackUsedCents,
    );
  }
}
