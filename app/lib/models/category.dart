import 'package:flutter/material.dart';

import 'transaction.dart';

/// Règles de validation pour une catégorie.
///
/// Permet de contraindre les montants, d'exiger une note, de limiter
/// les types de transactions autorisés, etc.
class CategoryValidationRules {
  final int? minAmountCents;
  final int? maxAmountCents;
  final bool requiredNote;
  final List<TransactionType> allowedTypes;

  const CategoryValidationRules({
    this.minAmountCents,
    this.maxAmountCents,
    this.requiredNote = false,
    this.allowedTypes = const [TransactionType.expense, TransactionType.income, TransactionType.transfer],
  });

  CategoryValidationRules copyWith({
    int? minAmountCents,
    int? maxAmountCents,
    bool? requiredNote,
    List<TransactionType>? allowedTypes,
  }) {
    return CategoryValidationRules(
      minAmountCents: minAmountCents ?? this.minAmountCents,
      maxAmountCents: maxAmountCents ?? this.maxAmountCents,
      requiredNote: requiredNote ?? this.requiredNote,
      allowedTypes: allowedTypes ?? this.allowedTypes,
    );
  }

  Map<String, dynamic> toJson() => {
    if (minAmountCents != null) 'minAmount': minAmountCents,
    if (maxAmountCents != null) 'maxAmount': maxAmountCents,
    'requiredNote': requiredNote,
    'allowedTypes': allowedTypes.map((t) => t.name).toList(),
  };

  factory CategoryValidationRules.fromJson(Map<String, dynamic> json) {
    return CategoryValidationRules(
      minAmountCents: (json['minAmount'] as num?)?.toInt(),
      maxAmountCents: (json['maxAmount'] as num?)?.toInt(),
      requiredNote: json['requiredNote'] as bool? ?? false,
      allowedTypes: (json['allowedTypes'] as List?)
          ?.map((e) => TransactionType.values.byName(e as String))
          .toList() ??
          [TransactionType.expense, TransactionType.income, TransactionType.transfer],
    );
  }

  /// Valide une transaction selon les règles de la catégorie.
  ///
  /// Retourne null si valide, sinon un message d'erreur.
  String? validateTransaction({
    required int amountCents,
    required TransactionType type,
    required String? notes,
  }) {
    if (minAmountCents != null && amountCents < minAmountCents!) {
      return 'Montant minimum : ${minAmountCents! / 100} €';
    }
    if (maxAmountCents != null && amountCents > maxAmountCents!) {
      return 'Montant maximum : ${maxAmountCents! / 100} €';
    }
    // Un remboursement n'est pas proposé dans les types à restreindre : il
    // reste possible quelle que soit la sélection.
    if (type != TransactionType.refund && !allowedTypes.contains(type)) {
      return 'Type de transaction non autorisé pour cette catégorie';
    }
    if (requiredNote && (notes == null || notes.trim().isEmpty)) {
      return 'Une note est obligatoire pour cette catégorie';
    }
    return null;
  }
}

/// Catégorie enrichie (LOT 9.2) — couleur, icône, règles de validation.
///
/// Remplace la liste simple de strings. Stockée en SQLite avec chiffrement
/// des champs sensibles (nom, règles). Couleur et icône en clair pour l'affichage.
class Category {
  final String id;
  final String name;
  final String color; // Hex ARGB, ex: #FF6B6B
  final int iconCodePoint; // CodePoint MaterialIcons, ex: 0xe3ae
  final String? iconFontFamily;
  final String? iconFontPackage;
  final CategoryValidationRules? validationRules;
  final bool isSystem; // Catégorie système (non supprimable)
  final bool isDeleted;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Catégorie parente (un seul niveau), `null` pour une catégorie principale.
  final String? parentId;

  const Category({
    required this.id,
    required this.name,
    this.color = '#757575',
    this.iconCodePoint = 0xe3ae, // category
    this.iconFontFamily,
    this.iconFontPackage,
    this.validationRules,
    this.isSystem = false,
    this.isDeleted = false,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
    this.parentId,
  });

  static const Map<int, IconData> _knownIcons = {
    0xe56c: Icons.restaurant,
    0xe1d7: Icons.directions_car,
    0xe88a: Icons.home,
    0xe02c: Icons.movie,
    0xe8cb: Icons.shopping_bag,
    0xe8b8: Icons.receipt_long,
    0xe548: Icons.local_hospital,
    0xe80c: Icons.school,
    0xe8f6: Icons.card_giftcard,
    0xe53d: Icons.flight,
    0xe8f4: Icons.payments,
    0xe3ae: Icons.category,
    0xe850: Icons.account_balance,
    0xe263: Icons.attach_money,
    0xe8cc: Icons.shopping_cart,
    0xe556: Icons.local_cafe,
    0xe561: Icons.fastfood,
    0xe570: Icons.local_gas_station,
    0xe530: Icons.directions_bus,
    0xe52f: Icons.directions_subway,
    0xe571: Icons.local_grocery_store,
    0xe040: Icons.music_note,
    0xe332: Icons.fitness_center,
    0xe873: Icons.description,
    0xe8b0: Icons.check_circle,
    0xe88e: Icons.info,
    0xe000: Icons.error,
    0xe8b6: Icons.search,
  };

  IconData get icon => _knownIcons[iconCodePoint] ?? Icons.category;

  Color get colorValue {
    final hex = color.replaceAll('#', '');
    return Color(int.parse('FF$hex', radix: 16));
  }

  Category copyWith({
    String? name,
    String? color,
    int? iconCodePoint,
    String? iconFontFamily,
    String? iconFontPackage,
    CategoryValidationRules? validationRules,
    bool? isSystem,
    bool? isDeleted,
    DateTime? updatedAt,
  }) {
    return Category(
      id: id,
      name: name ?? this.name,
      color: color ?? this.color,
      iconCodePoint: iconCodePoint ?? this.iconCodePoint,
      iconFontFamily: iconFontFamily ?? this.iconFontFamily,
      iconFontPackage: iconFontPackage ?? this.iconFontPackage,
      validationRules: validationRules ?? this.validationRules,
      isSystem: isSystem ?? this.isSystem,
      isDeleted: isDeleted ?? this.isDeleted,
      userId: userId,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      parentId: parentId,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'color': color,
    'iconCodePoint': iconCodePoint,
    'iconFontFamily': iconFontFamily,
    'iconFontPackage': iconFontPackage,
    'validationRules': validationRules?.toJson(),
    'isSystem': isSystem,
    'isDeleted': isDeleted,
    'userId': userId,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    if (parentId != null) 'parentId': parentId,
  };

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: json['id'] as String,
      name: json['name'] as String,
      color: json['color'] as String? ?? '#757575',
      iconCodePoint: json['iconCodePoint'] as int? ?? 0xe3ae,
      iconFontFamily: json['iconFontFamily'] as String?,
      iconFontPackage: json['iconFontPackage'] as String?,
      validationRules: json['validationRules'] != null
          ? CategoryValidationRules.fromJson(json['validationRules'] as Map<String, dynamic>)
          : null,
      isSystem: json['isSystem'] as bool? ?? false,
      isDeleted: json['isDeleted'] as bool? ?? false,
      userId: json['userId'] as String? ?? 'primary',
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      parentId: json['parentId'] as String?,
    );
  }
}