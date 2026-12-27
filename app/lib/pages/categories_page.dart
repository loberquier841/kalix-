import '../models/date_text.dart';
import '../services/database_service.dart';
import '../models/money.dart';
import 'package:kalix/services/privacy_service.dart';
import 'package:flutter/material.dart';

import '../models/category.dart';
import '../models/transaction.dart';
import '../services/app_scope.dart';
import '../services/category_repository.dart';
import '../services/category_service.dart';

const List<String> _palette = [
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
  '#37474F',
];

const List<IconData> _icons = [
  Icons.category,
  Icons.restaurant,
  Icons.directions_car,
  Icons.home,
  Icons.sports_esports,
  Icons.shopping_bag,
  Icons.subscriptions,
  Icons.local_hospital,
  Icons.school,
  Icons.card_giftcard,
  Icons.flight,
  Icons.payments,
];

Color _parseColor(String hex) {
  final value = int.tryParse(hex.replaceFirst('#', ''), radix: 16) ?? 0x757575;
  return Color(0xFF000000 | value);
}

class _CategoryDraft {
  final String name;
  final String colorHex;
  final int iconCodePoint;
  final CategoryValidationRules? rules;
  final String? parentId;

  const _CategoryDraft({
    this.parentId,
    required this.name,
    required this.colorHex,
    required this.iconCodePoint,
    this.rules,
  });
}

class CategoriesPage extends StatefulWidget {
  const CategoriesPage({super.key});

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  List<Category> _categories = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    final categories = await CategoryRepository.instance
        .getCategories(userId: AppScope.activeUserId);

    if (!mounted) return;

    setState(() {
      _categories = categories;
      _loading = false;
    });
  }

  Future<_CategoryDraft?> _showEditor({Category? existing}) {
    final nameController = TextEditingController(text: existing?.name ?? '');
    var color = existing?.color ?? _palette.first;
    var icon = existing?.iconCodePoint ?? _icons.first.codePoint;
    var requiredNote = existing?.validationRules?.requiredNote ?? false;
    // Un seul niveau : une catégorie qui a des sous-catégories reste principale.
    final hasChildren =
        existing != null && _categories.any((c) => c.parentId == existing.id);
    final parents = hasChildren
        ? const <Category>[]
        : _categories
            .where((c) => c.parentId == null && c.id != existing?.id)
            .toList();
    var parentId =
        parents.any((c) => c.id == existing?.parentId) ? existing?.parentId : null;
    final minController = TextEditingController(
      text: existing?.validationRules?.minAmountCents == null
          ? ''
          : (existing!.validationRules!.minAmountCents! / 100).toString(),
    );
    final maxController = TextEditingController(
      text: existing?.validationRules?.maxAmountCents == null
          ? ''
          : (existing!.validationRules!.maxAmountCents! / 100).toString(),
    );
    var allowedTypes = <String>{
      ...?existing?.validationRules?.allowedTypes.map((t) => t.name),
    };

    return showDialog<_CategoryDraft>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            int? parseCents(String value) {
              final normalized = value.replaceAll(',', '.').trim();
              if (normalized.isEmpty) return null;
              final euros = double.tryParse(normalized);
              if (euros == null || euros < 0) return null;
              return (euros * 100).round();
            }

            return AlertDialog(
              title: Text(existing == null
                  ? 'Nouvelle catégorie'
                  : 'Modifier la catégorie'),
              content: SizedBox(
                width: 460,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: nameController,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'Nom',
                          hintText: 'Ex. Restaurants',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      if (parents.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String?>(
                          initialValue: parentId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Sous-catégorie de',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Aucune (catégorie principale)'),
                            ),
                            ...parents.map((c) => DropdownMenuItem<String?>(
                                  value: c.id,
                                  child: Text(c.name),
                                )),
                          ],
                          onChanged: (value) => parentId = value,
                        ),
                      ],
                      const SizedBox(height: 16),
                      const Text('Couleur',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _palette.map((hex) {
                          final selected = hex == color;
                          return InkWell(
                            onTap: () => setDialogState(() => color = hex),
                            customBorder: const CircleBorder(),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: _parseColor(hex),
                                shape: BoxShape.circle,
                                border: selected
                                    ? Border.all(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface,
                                        width: 3)
                                    : null,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      const Text('Icône',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _icons.map((candidate) {
                          final selected = candidate.codePoint == icon;
                          return InkWell(
                            onTap: () => setDialogState(
                                () => icon = candidate.codePoint),
                            customBorder: const CircleBorder(),
                            child: CircleAvatar(
                              backgroundColor: selected
                                  ? Theme.of(context)
                                      .colorScheme
                                      .primaryContainer
                                  : Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest,
                              child: Icon(candidate),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      const Text('Validation (optionnel)',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: minController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Montant min (€)',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: maxController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Montant max (€)',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Note obligatoire'),
                        value: requiredNote,
                        onChanged: (value) =>
                            setDialogState(() => requiredNote = value),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          FilterChip(
                            label: const Text('Dépenses'),
                            selected: allowedTypes.contains('expense'),
                            onSelected: (selected) => setDialogState(() {
                              selected
                                  ? allowedTypes.add('expense')
                                  : allowedTypes.remove('expense');
                            }),
                          ),
                          FilterChip(
                            label: const Text('Revenus'),
                            selected: allowedTypes.contains('income'),
                            onSelected: (selected) => setDialogState(() {
                              selected
                                  ? allowedTypes.add('income')
                                  : allowedTypes.remove('income');
                            }),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  onPressed: () {
                    final name = nameController.text.trim();
                    if (name.isEmpty) return;
                    final min = parseCents(minController.text);
                    final max = parseCents(maxController.text);
                    final typeList = allowedTypes
                        .map((name) => TransactionType.values.firstWhere(
                              (type) => type.name == name,
                              orElse: () => TransactionType.expense,
                            ))
                        .toList();
                    final noConstraint = min == null &&
                        max == null &&
                        !requiredNote &&
                        (typeList.isEmpty || typeList.length == 3);
                    final rules = CategoryValidationRules(
                      minAmountCents: min,
                      maxAmountCents: max,
                      requiredNote: requiredNote,
                      allowedTypes: typeList.isEmpty
                          ? const [
                              TransactionType.expense,
                              TransactionType.income,
                              TransactionType.transfer,
                            ]
                          : typeList,
                    );
                    Navigator.pop(
                      context,
                      _CategoryDraft(
                        name: name,
                        colorHex: color,
                        iconCodePoint: icon,
                        rules: noConstraint ? null : rules,
                        parentId: parentId,
                      ),
                    );
                  },
                  child: Text(existing == null ? 'Ajouter' : 'Enregistrer'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _addCategory() async {
    final draft = await _showEditor();
    if (draft == null || !mounted) return;

    final exists = _categories.any(
      (category) => category.name.toLowerCase() == draft.name.toLowerCase(),
    );
    if (exists) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cette catégorie existe déjà.')),
      );
      return;
    }

    await CategoryRepository.instance.add(
      draft.name,
      colorHex: draft.colorHex,
      iconCodePoint: draft.iconCodePoint,
      validationRules: draft.rules,
      parentId: draft.parentId,
      userId: AppScope.activeUserId,
    );
    // Garde la liste historique synchronisée pour les formulaires existants.
    await CategoryService.addCategory(draft.name, userId: AppScope.activeUserId);

    await _loadCategories();
  }

  Future<void> _editCategory(Category category) async {
    final draft = await _showEditor(existing: category);
    if (draft == null || !mounted) return;

    final exists = _categories.any(
      (item) =>
          item.id != category.id &&
          item.name.toLowerCase() == draft.name.toLowerCase(),
    );
    if (exists) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cette catégorie existe déjà.')),
      );
      return;
    }

    final updated = Category(
      id: category.id,
      name: draft.name,
      color: draft.colorHex,
      iconCodePoint: draft.iconCodePoint,
      iconFontFamily: category.iconFontFamily,
      iconFontPackage: category.iconFontPackage,
      validationRules: draft.rules,
      isSystem: category.isSystem,
      isDeleted: category.isDeleted,
      userId: category.userId,
      createdAt: category.createdAt,
      updatedAt: DateTime.now().toUtc(),
      parentId: draft.parentId,
    );
    await CategoryRepository.instance
        .update(updated, userId: AppScope.activeUserId);

    if (draft.name != category.name) {
      await DatabaseService.instance.logCategoryChange(
          '« ${category.name} » renommée en « ${draft.name} »',
          userId: AppScope.activeUserId);
      await DatabaseService.instance.renameCategoryEverywhere(
          category.name, draft.name,
          userId: AppScope.activeUserId);
      await CategoryService.renameCategory(
        category.name,
        draft.name,
        userId: AppScope.activeUserId,
      );
    }

    await _loadCategories();
  }

  Future<void> _showHistory() async {
    final lines = await DatabaseService.instance
        .getTransactionHistory('@categories', userId: AppScope.activeUserId);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Historique des catégories'),
        contentPadding: const EdgeInsets.all(20),
        children: [
          if (lines.isEmpty) const Text('Aucun changement.'),
          for (final line in lines)
            Text('${DateText.day(line.at.toLocal())} : ${line.changes}'),
        ],
      ),
    );
  }

  /// Tout ce qui portait [category] passe dans une autre catégorie.
  Future<void> _mergeCategory(Category category) async {
    final target = await showDialog<Category>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('Fusionner « ${category.name} » dans…'),
        children: [
          for (final other in _categories)
            if (other.id != category.id)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, other),
                child: Text(other.name),
              ),
        ],
      ),
    );
    if (target == null) return;
    final user = AppScope.activeUserId;
    await DatabaseService.instance
        .renameCategoryEverywhere(category.name, target.name, userId: user);
    await CategoryRepository.instance.delete(category.id, userId: user);
    await CategoryService.deleteCategory(category.name, userId: user);
    await DatabaseService.instance.logCategoryChange(
        '« ${category.name} » fusionnée dans « ${target.name} »',
        userId: user);
    await _loadCategories();
  }

  Future<void> _deleteCategory(Category category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Supprimer la catégorie ?'),
          content: Text(
            'La catégorie « ${category.name} » sera retirée de la liste. '
            'Les transactions existantes sont conservées.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Supprimer'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    await CategoryRepository.instance
        .delete(category.id, userId: AppScope.activeUserId);
    await CategoryService.deleteCategory(category.name,
        userId: AppScope.activeUserId);
    await DatabaseService.instance.logCategoryChange(
        '« ${category.name} » supprimée',
        userId: AppScope.activeUserId);

    await _loadCategories();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _showHistory,
                icon: const Icon(Icons.history, size: 18),
                label: const Text('Historique'),
              ),
            ),
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Catégories',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Organise tes revenus et tes dépenses, avec couleur, '
                        'icône et règles de validation.',
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: _addCategory,
                  icon: const Icon(Icons.add),
                  label: const Text('Ajouter'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _categories.isEmpty
                      ? const Center(child: Text('Aucune catégorie.'))
                      : ListView.separated(
                          itemCount: _categories.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final category = _categories[index];
                            final color = _parseColor(category.color);
                            return Card(
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor:
                                      color.withValues(alpha: 0.18),
                                  foregroundColor: color,
                                  child: Icon(category.icon),
                                ),
                                title: Text(category.name),
                                subtitle: Text(
                                  _subtitleFor(category),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: PopupMenuButton<String>(
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      _editCategory(category);
                                    } else if (value == 'merge') {
                                      _mergeCategory(category);
                                    } else if (value == 'delete') {
                                      _deleteCategory(category);
                                    }
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: ListTile(
                                        leading: Icon(Icons.edit),
                                        title: Text('Modifier'),
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'merge',
                                      child: ListTile(
                                        leading: Icon(Icons.merge_rounded),
                                        title: Text('Fusionner'),
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: ListTile(
                                        leading: Icon(Icons.delete_outline),
                                        title: Text('Supprimer'),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  String _subtitleFor(Category category) {
    final parent =
        _categories.where((c) => c.id == category.parentId).firstOrNull;
    final rules = _rulesSubtitle(category);
    if (parent == null) return rules;
    return ['Sous-catégorie de ${parent.name}', if (rules.isNotEmpty) rules]
        .join(' · ');
  }

  String _rulesSubtitle(Category category) {
    final rules = category.validationRules;
    if (rules == null) return category.isSystem ? 'Catégorie par défaut' : '';
    final parts = <String>[];
    if (rules.minAmountCents != null) {
      parts.add(PrivacyService.mask('min ${(rules.minAmountCents! / 100).toStringAsFixed(2)} ${Money.symbol}'));
    }
    if (rules.maxAmountCents != null) {
      parts.add(PrivacyService.mask('max ${(rules.maxAmountCents! / 100).toStringAsFixed(2)} ${Money.symbol}'));
    }
    if (rules.requiredNote) parts.add('note obligatoire');
    final restricted = rules.allowedTypes.length < 3;
    if (restricted && rules.allowedTypes.isNotEmpty) {
      parts.add(rules.allowedTypes
          .map((t) => t == TransactionType.expense ? 'dépenses' : 'revenus')
          .join('/'));
    }
    return parts.join(' · ');
  }
}
