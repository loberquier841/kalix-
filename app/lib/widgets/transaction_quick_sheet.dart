import '../pages/comparator_page.dart';
import '../services/appearance_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/category.dart';
import '../models/money.dart';
import '../models/transaction.dart';
import '../services/spending_cap_service.dart';
import '../services/app_scope.dart';
import '../services/category_repository.dart';
import '../services/database_service.dart';
import '../theme/tena_theme.dart';

/// Ouvre la feuille de saisie rapide d'une opération.
///
/// Retourne `true` si une transaction a réellement été enregistrée, `null` si
/// la feuille a été refermée sans action : l'appelant utilise cette valeur
/// pour savoir si ses données doivent être rechargées.
Future<bool?> showTenaQuickTransactionSheet(
  BuildContext context, {
  TransactionType initialType = TransactionType.expense,
  bool quick = false,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (context) =>
        TenaQuickTransactionSheet(initialType: initialType, quick: quick),
  );
}

/// Feuille de saisie rapide, pensée pour l'écran tactile d'un téléphone.
///
/// Un clavier numérique dédié remplace le clavier système pour le montant :
/// plus lisible, jamais décalé par le correcteur automatique, et les cibles
/// dépassent 48 dp. La catégorie se choisit d'un pouce via des puces
/// horizontales plutôt que par un menu déroulant étroit.
class TenaQuickTransactionSheet extends StatefulWidget {
  final TransactionType initialType;
  final bool quick;

  const TenaQuickTransactionSheet({
    super.key,
    this.initialType = TransactionType.expense,
    this.quick = false,
  });

  @override
  State<TenaQuickTransactionSheet> createState() =>
      _TenaQuickTransactionSheetState();
}

class _TenaQuickTransactionSheetState extends State<TenaQuickTransactionSheet>
    with SingleTickerProviderStateMixin {
  final DatabaseService _database = DatabaseService.instance;

  final TextEditingController _descriptionController = TextEditingController();
  final FocusNode _descriptionFocus = FocusNode();

  late AnimationController _anim;
  late Animation<double> _curve;

  TransactionType _type = TransactionType.expense;
  DateTime _date = DateTime.now();

  /// Montant affiché, saisi via le pavé numérique (texte brut, jamais un
  /// flottant intermédiaire : la conversion en centimes se fait à l'enregistrement).
  String _amountText = '';

  /// Catégorie sélectionnée, `null` tant que la liste charge.
  String? _category;
  Category? _selectedCategoryObject;
  List<String> _categories = const [];
  List<Category> _categoryObjects = const [];
  bool _saving = false;

  bool get _isValid {
    final cents = _amountCents;
    return cents > 0 && _category != null;
  }

  // Tolérant : un champ vide ou illisible vaut 0 (le bouton reste désactivé),
  // au lieu de lever FormatException à chaque affichage du formulaire.
  int get _amountCents => Money.tryParseToCents(_amountText) ?? 0;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..forward();
    _curve = CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic);
    _loadCategories();
  }

  @override
  void dispose() {
    _anim.dispose();
    _descriptionController.dispose();
    _descriptionFocus.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    final categories = await CategoryRepository.instance.getCategories(
      userId: AppScope.activeUserId,
    );

    if (!mounted) return;

    setState(() {
      _categoryObjects = categories;
      _categories = categories.map((c) => c.name).toList();
      _category = _categories.isNotEmpty ? _categories.first : null;
    });
  }

  void _appendDigit(String digit) {
    const maxChars = 10;

    // Une seule virgule, cinq décimales utiles réduites à deux : on borne la
    // saisie dès la frappe pour qu'aucune valeur incohérente n'atteigne
    // l'enregistrement.
    if ((digit == ',' && _amountText.contains(',')) ||
        _amountText.length >= maxChars) {
      return;
    }

    if (digit != ',' && _amountText.contains(',')) {
      final decimals = _amountText.split(',')[1];
      if (decimals.length >= 2) return;
    }

    setState(() {
      if (_amountText.isEmpty && digit == ',') {
        _amountText = '0,';
        return;
      }
      _amountText += digit;
    });
  }

  void _backspace() {
    if (_amountText.isEmpty) return;

    setState(() {
      _amountText = _amountText.substring(0, _amountText.length - 1);
    });
  }

  void _clearAll() {
    setState(() {
      _amountText = '';
    });
  }

  Future<void> _chooseDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (selected == null) return;

    setState(() {
      _date = DateTime(
        selected.year,
        selected.month,
        selected.day,
        _date.hour,
        _date.minute,
      );
    });
  }

  Future<void> _save() async {
    if (!mounted || !_isValid || _saving) return;

    final description = _descriptionController.text.trim();
    final validationError = _selectedCategoryObject?.validationRules
        ?.validateTransaction(
          amountCents: _amountCents,
          type: _type,
          notes: description,
        );
    if (validationError != null) {
      if (mounted) tenaShowSnack(context, validationError);
      return;
    }

    setState(() => _saving = true);

    final transaction = Transaction(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      amountCents: _amountCents,
      category: _category ?? 'Autre',
      description: description,
      date: _date,
      type: _type,
      notes: description,
    );

    try {
      final blocked = await SpendingCapService.check(
        transaction,
        userId: AppScope.activeUserId,
      );
      if (blocked != null) {
        if (mounted) {
          setState(() => _saving = false);
          tenaShowSnack(context, blocked);
        }
        return;
      }

      await _database.insertTransaction(
        transaction,
        userId: AppScope.activeUserId,
      );

      if (mounted) {
        HapticFeedback.mediumImpact();
        tenaShowSnack(
          context,
          transaction.type == TransactionType.income
              ? 'Revenu enregistré : ${tenaMoney(transaction.amount, showSign: true)}'
              : 'Dépense enregistrée : ${tenaMoney(-transaction.amount, showSign: true)}',
        );
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        tenaShowSnack(context, 'Enregistrement impossible : $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // La feuille doit remonter au-dessus du clavier système pour le champ
    // description : le pad de saisie du montant reste ainsi visible.
    final insets = MediaQuery.of(context).viewInsets.bottom;
    final keyboardOpen = insets > 0;

    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) {
        return FadeTransition(opacity: _curve, child: child);
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: keyboardOpen ? insets : 0),
        child: Container(
          decoration: BoxDecoration(
            color: TenaColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: TenaColors.border),
              left: BorderSide(color: TenaColors.border),
              right: BorderSide(color: TenaColors.border),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(top: 10, bottom: 8),
                      decoration: BoxDecoration(
                        color: TenaColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  _typeSelector(),
                  _amountDisplay(),
                  _categorySelector(),
                  _descriptionField(),
                  _dateRow(),
                  _keypad(),
                  _compareHint(),
                  _saveButton(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _typeSelector() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TenaSpacing.lg,
        TenaSpacing.sm,
        TenaSpacing.lg,
        0,
      ),
      child: SegmentedButton<TransactionType>(
        style: ButtonStyle(
          visualDensity: VisualDensity.comfortable,
          side: WidgetStatePropertyAll(
            BorderSide(color: TenaColors.border),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return TenaColors.gold.withValues(alpha: 0.16);
            }
            return TenaColors.surfaceRaised;
          }),
        ),
        segments: const [
          ButtonSegment(
            value: TransactionType.expense,
            label: Text('Dépense'),
            icon: Icon(Icons.north_east_rounded, size: 16),
          ),
          ButtonSegment(
            value: TransactionType.income,
            label: Text('Revenu'),
            icon: Icon(Icons.south_west_rounded, size: 16),
          ),
        ],
        selected: {_type},
        onSelectionChanged: (selection) {
          HapticFeedback.selectionClick();
          setState(() => _type = selection.first);
        },
      ),
    );
  }

  Widget _amountDisplay() {
    final shown = _amountText.isEmpty ? '0,00' : _amountText;

    return Container(
      margin: const EdgeInsets.fromLTRB(
        TenaSpacing.lg,
        TenaSpacing.lg,
        TenaSpacing.lg,
        TenaSpacing.sm,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: TenaSpacing.lg,
        vertical: TenaSpacing.md,
      ),
      decoration: BoxDecoration(
        color: TenaColors.background,
        borderRadius: TenaRadius.lg,
        border: Border.all(color: TenaColors.gold.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '$shown ${Money.symbol}',
                maxLines: 1,
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                  color: _amountText.isEmpty
                      ? TenaColors.textTertiary
                      : (_type == TransactionType.income
                            ? TenaColors.success
                            : TenaColors.textPrimary),
                ),
              ),
            ),
          ),
          if (_amountText.isNotEmpty)
            IconButton(
              tooltip: 'Effacer',
              onPressed: _clearAll,
              icon: Icon(
                Icons.backspace_outlined,
                size: 20,
                color: TenaColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _categorySelector() {
    if (_categories.isEmpty) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: TenaSpacing.lg),
        child: Row(
          children: [
            Icon(
              Icons.category_outlined,
              size: 16,
              color: TenaColors.textTertiary,
            ),
            SizedBox(width: TenaSpacing.sm),
            Expanded(
              child: Text(
                'Aucune catégorie : crée-en depuis l\'onglet Catégories. '
                '« Autre » sera utilisée.',
                style: TextStyle(fontSize: 12, color: TenaColors.textSecondary),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: TenaSpacing.xs),
      child: SizedBox(
        height: 40,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: TenaSpacing.lg),
          itemCount: _categories.length,
          separatorBuilder: (_, __) => const SizedBox(width: TenaSpacing.sm),
          itemBuilder: (context, index) {
            final category = _categories[index];
            final selected = category == _category;

            return ChoiceChip(
              label: Text(category),
              selected: selected,
              visualDensity: VisualDensity.comfortable,
              labelStyle: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? TenaColors.gold : TenaColors.textSecondary,
              ),
              selectedColor: TenaColors.gold.withValues(alpha: 0.16),
              backgroundColor: TenaColors.surfaceRaised,
              side: BorderSide(
                color: selected
                    ? TenaColors.gold.withValues(alpha: 0.4)
                    : TenaColors.border,
              ),
              shape: RoundedRectangleBorder(borderRadius: TenaRadius.sm),
              onSelected: (_) {
                setState(() {
                  _category = category;
                  _selectedCategoryObject = _categoryObjects.firstWhere(
                    (c) => c.name == category,
                    orElse: () => _categoryObjects.first,
                  );
                });
              },
            );
          },
        ),
      ),
    );
  }

  Widget _descriptionField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TenaSpacing.lg,
        TenaSpacing.sm,
        TenaSpacing.lg,
        0,
      ),
      child: TextField(
        controller: _descriptionController,
        focusNode: _descriptionFocus,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          hintText: 'Description (ex. Courses Carrefour)',
          hintStyle: TextStyle(
            color: TenaColors.textTertiary,
            fontSize: 13.5,
          ),
          filled: true,
          fillColor: TenaColors.surfaceRaised,
          isDense: true,
          prefixIcon: Icon(
            Icons.edit_outlined,
            size: 17,
            color: TenaColors.textTertiary,
          ),
          border: OutlineInputBorder(
            borderRadius: TenaRadius.md,
            borderSide: BorderSide(color: TenaColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: TenaRadius.md,
            borderSide: BorderSide(color: TenaColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: TenaRadius.md,
            borderSide: BorderSide(
              color: TenaColors.gold.withValues(alpha: 0.5),
            ),
          ),
        ),
        style: TextStyle(fontSize: 14, color: TenaColors.textPrimary),
      ),
    );
  }

  Widget _dateRow() {
    final isToday =
        _date.year == DateTime.now().year &&
        _date.month == DateTime.now().month &&
        _date.day == DateTime.now().day;
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final isYesterday =
        _date.year == yesterday.year &&
        _date.month == yesterday.month &&
        _date.day == yesterday.day;

    String label;
    if (isToday) {
      label = 'Aujourd\'hui';
    } else if (isYesterday) {
      label = 'Hier';
    } else {
      label =
          '${_date.day.toString().padLeft(2, '0')}/'
          '${_date.month.toString().padLeft(2, '0')}/${_date.year}';
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TenaSpacing.lg,
        TenaSpacing.sm,
        TenaSpacing.lg,
        TenaSpacing.sm,
      ),
      child: Row(
        children: [
          Icon(
            Icons.calendar_today_rounded,
            size: 15,
            color: TenaColors.textTertiary,
          ),
          const SizedBox(width: TenaSpacing.sm),
          Text('DATE : ', style: TenaLabels.overline),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: TenaColors.textPrimary,
              ),
            ),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: () {
              setState(() => _date = DateTime.now());
            },
            icon: const Icon(Icons.today_rounded, size: 16),
            label: const Text('Aujourd\'hui'),
            style: TextButton.styleFrom(
              foregroundColor: TenaColors.gold,
              visualDensity: VisualDensity.comfortable,
            ),
          ),
          IconButton(
            tooltip: 'Changer la date',
            onPressed: _chooseDate,
            icon: Icon(
              Icons.date_range_rounded,
              size: 18,
              color: TenaColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _keypad() {
    const keys = <List<String>>[
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TenaSpacing.lg),
      child: Column(
        children: [
          for (final row in keys)
            Row(
              children: [
                for (final key in row)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: _KeyCap(
                        label: key,
                        onPressed: () => _appendDigit(key),
                      ),
                    ),
                  ),
              ],
            ),
          // IntrinsicHeight : sans lui, `stretch` dans une Column non bornée
          // donne une hauteur infinie et la ligne « , 0 ⌫ » disparaît.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: _KeyCap(
                      label: ',',
                      onPressed: () => _appendDigit(','),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: _KeyCap(
                      label: '0',
                      onPressed: () => _appendDigit('0'),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Material(
                      color: TenaColors.surfaceRaised,
                      borderRadius: TenaRadius.md,
                      child: InkWell(
                        onLongPress: _clearAll,
                        onTap: _backspace,
                        borderRadius: TenaRadius.md,
                        child: Center(
                          child: Icon(
                            Icons.backspace_outlined,
                            color: TenaColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const _shopping = [
    'courses', 'alimentation', 'shopping', 'achat', 'maison', 'loisir',
    'vêtement', 'high-tech',
  ];

  /// Avant un achat : proposer de comparer, sans rien imposer.
  Widget _compareHint() {
    final category = (_category ?? '').toLowerCase();
    if (_type != TransactionType.expense ||
        !AppearanceService.instance.isShown('Comparateur') ||
        !_shopping.any(category.contains)) {
      return const SizedBox.shrink();
    }
    return TextButton.icon(
      onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ComparatorPage())),
      icon: const Icon(Icons.compare_arrows, size: 18),
      label: const Text('Pas encore acheté ? Comparer les prix'),
    );
  }

  Widget _saveButton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TenaSpacing.lg,
        TenaSpacing.md,
        TenaSpacing.lg,
        TenaSpacing.lg,
      ),
      child: SizedBox(
        height: 52,
        child: FilledButton(
          style: ButtonStyle(
            backgroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.disabled)) {
                return TenaColors.surfaceRaised;
              }
              return TenaColors.gold;
            }),
            foregroundColor: const WidgetStatePropertyAll(Colors.black),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: TenaRadius.lg),
            ),
          ),
          onPressed: _isValid && !_saving ? _save : null,
          child: _saving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.black,
                  ),
                )
              : Text(
                  'Enregistrer la ${_type == TransactionType.income ? 'recette' : 'dépense'}',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
        ),
      ),
    );
  }
}

/// Touche du pavé numérique : zone tactile ≥ 48 dp, retour haptique.
class _KeyCap extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _KeyCap({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: TenaColors.surfaceRaised,
      borderRadius: TenaRadius.md,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onPressed();
        },
        borderRadius: TenaRadius.md,
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: TenaColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Snackbar partagé, aux couleurs TENΛ : évite de recopier le style dans chaque
/// écran et garantit que les messages restent lisibles sur les deux thèmes.
void tenaShowSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: TenaColors.surfaceRaised,
        shape: RoundedRectangleBorder(borderRadius: TenaRadius.md),
        content: Text(
          message,
          style: TextStyle(color: TenaColors.textPrimary, fontSize: 13.5),
        ),
      ),
    );
}
