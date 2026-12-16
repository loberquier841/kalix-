/// Service de haut niveau pour les catégories enrichies (v13).
///
/// Source de vérité : table SQLite `categories` via [DatabaseService]. Les
/// catégories historiques stockées dans SharedPreferences ([CategoryService])
/// sont importées une seule fois pour ne rien perdre. Les noms et règles sont
/// chiffrés au repos par la couche DB.
library;

import '../models/category.dart';
import 'app_scope.dart';
import 'category_service.dart';
import 'database_service.dart';

class _CategorySeed {
  final String name;
  final String colorHex;
  final int iconCodePoint;

  const _CategorySeed(this.name, this.colorHex, this.iconCodePoint);
}

/// Couleurs et icônes par défaut des catégories historiques.
const List<_CategorySeed> _defaultSeeds = [
  _CategorySeed('Alimentation', '#EF6C00', 0xe56c),
  _CategorySeed('Transport', '#1565C0', 0xe1d7),
  _CategorySeed('Logement', '#6A1B9A', 0xe88a),
  _CategorySeed('Loisirs', '#AD1457', 0xe02c),
  _CategorySeed('Shopping', '#00838F', 0xe8cb),
  _CategorySeed('Abonnements', '#4527A0', 0xe8b8),
  _CategorySeed('Santé', '#C62828', 0xe548),
  _CategorySeed('Éducation', '#2E7D32', 0xe80c),
  _CategorySeed('Cadeaux', '#F9A825', 0xe8f6),
  _CategorySeed('Voyages', '#0277BD', 0xe53d),
  _CategorySeed('Salaire', '#2E7D32', 0xe8f4),
  _CategorySeed('Autres', '#616161', 0xe3ae),
];

class CategoryRepository {
  CategoryRepository._();

  static final CategoryRepository instance = CategoryRepository._();

  static Future<void>? _seeding;

  /// Réinitialise le cache d'amorçage (tests / changement de profil).
  static void resetSeedCache() {
    _seeding = null;
  }

  /// Garantit la présence des catégories par défaut + historiques.
  ///
  /// Idempotent : une seule exécution par processus. Si la table contient déjà
  /// des lignes pour le profil, rien n'est modifié.
  Future<void> ensureSeeded({String? userId}) {
    userId ??= AppScope.activeUserId;
    return _seeding ??= _seed(userId);
  }

  Future<void> _seed(String userId) async {
    final existing = await DatabaseService.instance
        .getCategories(includeDeleted: true, userId: userId);
    if (existing.isNotEmpty) return;

    var legacyNames = <String>[];
    try {
      legacyNames = await CategoryService.getCategories(userId: userId);
    } catch (_) {
      legacyNames = const [];
    }

    final now = DateTime.now().toUtc();
    final known = <String>{};
    final seeds = <_CategorySeed>[];

    for (final seed in _defaultSeeds) {
      seeds.add(seed);
      known.add(seed.name.toLowerCase());
    }
    for (final name in legacyNames) {
      final trimmed = name.trim();
      if (trimmed.isEmpty) continue;
      if (!known.add(trimmed.toLowerCase())) continue;
      seeds.add(_CategorySeed(
        trimmed,
        _fallbackColor(trimmed),
        0xe3ae,
      ));
    }

    for (var i = 0; i < seeds.length; i++) {
      final seed = seeds[i];
      final category = Category(
        id: 'cat_${_slug(seed.name)}',
        name: seed.name,
        color: seed.colorHex,
        iconCodePoint: seed.iconCodePoint,
        isSystem: i < _defaultSeeds.length,
        userId: userId,
        createdAt: now,
        updatedAt: now,
      );
      await DatabaseService.instance.insertCategory(category, userId: userId);
    }
  }

  String _fallbackColor(String name) {
    const palette = [
      '#EF6C00',
      '#1565C0',
      '#6A1B9A',
      '#AD1457',
      '#00838F',
      '#4527A0',
      '#C62828',
      '#2E7D32',
      '#F9A825',
      '#0277BD',
      '#616161',
    ];
    var hash = 0;
    for (final unit in name.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return palette[hash % palette.length];
  }

  String _slug(String name) {
    final normalized = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final base = normalized.isEmpty ? 'categorie' : normalized;
    return '${base}_${DateTime.now().microsecondsSinceEpoch}_${base.hashCode & 0xffff}';
  }

  Future<List<Category>> getCategories({
    bool includeDeleted = false,
    String? userId,
  }) async {
    userId ??= AppScope.activeUserId;
    await ensureSeeded(userId: userId);
    final categories = await DatabaseService.instance
        .getCategories(includeDeleted: includeDeleted, userId: userId);
    categories.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return categories;
  }

  Future<Category?> getCategory(
    String id, {
    String? userId,
  }) {
    userId ??= AppScope.activeUserId;
    return DatabaseService.instance.getCategoryById(id, userId: userId);
  }

  Future<Category> add(
    String name, {
    String colorHex = '#757575',
    int iconCodePoint = 0xe3ae,
    CategoryValidationRules? validationRules,
    String? parentId,
    String? userId,
  }) async {
    userId ??= AppScope.activeUserId;
    final now = DateTime.now().toUtc();
    final category = Category(
      id: 'cat_${now.microsecondsSinceEpoch}_${name.hashCode & 0xffff}',
      name: name.trim(),
      color: colorHex,
      iconCodePoint: iconCodePoint,
      validationRules: validationRules,
      parentId: parentId,
      userId: userId,
      createdAt: now,
      updatedAt: now,
    );
    await DatabaseService.instance.insertCategory(category, userId: userId);
    return category;
  }

  Future<void> update(
    Category category, {
    String? userId,
  }) {
    userId ??= AppScope.activeUserId;
    return DatabaseService.instance.updateCategory(
      category.copyWith(updatedAt: DateTime.now().toUtc()),
      userId: userId,
    );
  }

  Future<void> delete(
    String id, {
    String? userId,
  }) {
    userId ??= AppScope.activeUserId;
    return DatabaseService.instance.deleteCategory(id, userId: userId);
  }

  Future<void> restore(
    String id, {
    String? userId,
  }) {
    userId ??= AppScope.activeUserId;
    return DatabaseService.instance.restoreCategory(id, userId: userId);
  }

  /// Retrouve une catégorie par son nom (insensible à la casse).
  Future<Category?> findByName(
    String name, {
    String? userId,
  }) async {
    userId ??= AppScope.activeUserId;
    final categories = await getCategories(userId: userId);
    final needle = name.trim().toLowerCase();
    for (final category in categories) {
      if (category.name.toLowerCase() == needle) return category;
    }
    return null;
  }
}
