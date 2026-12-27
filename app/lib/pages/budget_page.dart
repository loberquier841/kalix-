import '../services/appearance_service.dart';
import '../widgets/budget_modes.dart';
import '../widgets/rule_503020_dialog.dart';
import '../services/budget_insights.dart';
import '../services/category_learning.dart';
import '../models/money.dart';
import 'package:kalix/services/privacy_service.dart';
import 'package:flutter/material.dart';

import '../models/transaction.dart';
import '../services/budget_service.dart';
import '../services/category_service.dart';
import '../services/app_scope.dart';
import '../services/database_service.dart';
import '../theme/tena_theme.dart';
import '../widgets/period_budgets_section.dart';
import '../widgets/tena_card.dart';

class BudgetPage extends StatefulWidget {
  final DateTime month;

  const BudgetPage({super.key, required this.month});

  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> {
  final DatabaseService _database = DatabaseService.instance;

  List<String> _categories = [];
  List<Transaction> _transactions = [];

  /// Budgets par catégorie, chargés une seule fois par chargement.
  /// Auparavant un FutureBuilder était créé directement dans build(), ce qui
  /// relisait les préférences à chaque reconstruction et faisait clignoter les
  /// cartes au premier affichage.
  Map<String, double> _categoryBudgets = {};
  Map<String, bool> _categoryCarryOver = {};

  double _globalBudget = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant BudgetPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.month.year != widget.month.year ||
        oldWidget.month.month != widget.month.month) {
      _load();
    }
  }

  Future<void> _load() async {
    final categories = await CategoryService.getCategories(userId: AppScope.activeUserId);
    final transactions = await _database.getTransactions(userId: AppScope.activeUserId);
    final globalBudget = await BudgetService.getGlobalBudget(userId: AppScope.activeUserId);

    final categoryBudgets = <String, double>{};
    final categoryCarryOver = <String, bool>{};

    for (final category in categories) {
      // Montant effectivement disponible ce mois-ci : identique au montant
      // réglé si le report n'est pas activé pour cette catégorie, sinon
      // augmenté du solde non dépensé des mois précédents.
      categoryBudgets[category] = await BudgetService.getEffectiveCategoryBudget(
          category, widget.month, userId: AppScope.activeUserId);
      categoryCarryOver[category] = await BudgetService.getCategoryBudgetCarryOverEnabled(
          category, userId: AppScope.activeUserId);
    }

    final parents = parentNames(await DatabaseService.instance
        .getCategories(userId: AppScope.activeUserId));

    if (!mounted) return;

    setState(() {
      _parents = parents;
      _categories = categories;
      _transactions = transactions;
      _globalBudget = globalBudget;
      _categoryBudgets = categoryBudgets;
      _categoryCarryOver = categoryCarryOver;
      _loading = false;
    });
  }

  List<Transaction> get _monthExpenses {
    return _transactions.where((transaction) {
      return transaction.type == TransactionType.expense &&
          transaction.date.year == widget.month.year &&
          transaction.date.month == widget.month.month;
    }).toList();
  }

  double get _totalExpenses {
    return _monthExpenses.fold(
      0,
      (sum, transaction) => sum + transaction.amount,
    );
  }

  /// Sous-catégorie vers catégorie parente : la dépense compte dans les deux.
  Map<String, String> _parents = const {};

  double _categorySpent(String category) {
    return _monthExpenses
        .where((transaction) =>
            transaction.category == category ||
            _parents[transaction.category] == category)
        .fold(0, (sum, transaction) => sum + transaction.amount);
  }

  String _monthName() {
    const months = [
      'Janvier',
      'Février',
      'Mars',
      'Avril',
      'Mai',
      'Juin',
      'Juillet',
      'Août',
      'Septembre',
      'Octobre',
      'Novembre',
      'Décembre',
    ];

    return '${months[widget.month.month - 1]} ${widget.month.year}';
  }

  Future<void> _editGlobalBudget() async {
    final controller = TextEditingController(
      text: _globalBudget == 0
          ? ''
          : _globalBudget.toStringAsFixed(2).replaceAll('.', ','),
    );

    final value = await showDialog<double>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Budget mensuel global'),
          content: TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Montant',
              suffixText: '${Money.symbol}',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () {
                final amount = double.tryParse(
                  controller.text.replaceAll(',', '.'),
                );

                if (amount == null || amount < 0) return;

                Navigator.pop(dialogContext, amount);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (value == null) return;

    await BudgetService.setGlobalBudget(value, userId: AppScope.activeUserId);
    await _load();
  }

  /// Propose un budget pour chaque catégorie qui n'en a pas encore, d'après
  /// les trois derniers mois. Rien n'est écrit avant validation.
  Future<void> _createBudgetsAutomatically() async {
    final userId = AppScope.activeUserId;
    final now = DateTime.now();
    final proposals = <String, double>{};
    for (final category in _categories) {
      final current =
          await BudgetService.getCategoryBudget(category, userId: userId);
      if (current > 0) continue;
      final suggested =
          BudgetService.suggestMonthlyBudget(_transactions, category, now);
      if (suggested != null) proposals[category] = suggested;
    }
    if (!mounted) return;

    if (proposals.isEmpty) {
      tenaShowSnack(
        context,
        'Rien à proposer : il faut des dépenses sur les trois derniers mois, '
        'dans des catégories encore sans budget.',
      );
      return;
    }

    final selected = proposals.keys.toSet();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Budgets proposés'),
          content: SizedBox(
            width: 420,
            child: ListView(
              shrinkWrap: true,
              children: [
                const Text(
                  'Moyenne de tes dépenses des trois derniers mois, arrondie. '
                  'Décoche ce que tu ne veux pas.',
                ),
                for (final entry in proposals.entries)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(entry.key),
                    subtitle: Text(PrivacyService.mask('${entry.value.toStringAsFixed(0)} ${Money.symbol} par mois')),
                    value: selected.contains(entry.key),
                    onChanged: (checked) => setDialogState(() {
                      checked == true
                          ? selected.add(entry.key)
                          : selected.remove(entry.key);
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed:
                  selected.isEmpty ? null : () => Navigator.pop(context, true),
              child: const Text('Créer ces budgets'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;

    for (final category in selected) {
      await BudgetService.setCategoryBudget(category, proposals[category]!,
          userId: userId);
    }
    await _load();
  }

  Future<void> _editCategoryBudget(String category) async {
    final current = await BudgetService.getCategoryBudget(category, userId: AppScope.activeUserId);
    final currentCarryOver = await BudgetService.getCategoryBudgetCarryOverEnabled(
        category, userId: AppScope.activeUserId);

    if (!mounted) return;

    final controller = TextEditingController(
      text: current == 0 ? '' : current.toStringAsFixed(2).replaceAll('.', ','),
    );
    var carryOver = currentCarryOver;
    final suggestion = BudgetService.suggestMonthlyBudget(
      await DatabaseService.instance.getTransactions(userId: AppScope.activeUserId),
      category,
      DateTime.now(),
    );
    if (!mounted) return;

    final result = await showDialog<(double, bool)>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: Text('Budget : $category'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Montant mensuel',
                      suffixText: '${Money.symbol}',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (suggestion != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: Text(
                            PrivacyService.mask('Proposé : ${suggestion.toStringAsFixed(0)} ${Money.symbol} (moyenne des 3 derniers mois)')),
                        onPressed: () => controller.text = suggestion.toStringAsFixed(0),
                      ),
                    ),
                  const SizedBox(height: TenaSpacing.md),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Reporter le solde non dépensé'),
                    subtitle: const Text(
                      "Ce qui n'est pas dépensé ce mois-ci s'ajoute au budget du mois suivant.",
                    ),
                    value: carryOver,
                    onChanged: (v) => setDialogState(() => carryOver = v),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  onPressed: () {
                    final amount = double.tryParse(
                      controller.text.replaceAll(',', '.'),
                    );

                    if (amount == null || amount < 0) return;

                    Navigator.pop(dialogContext, (amount, carryOver));
                  },
                  child: const Text('Enregistrer'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();

    if (result == null) return;
    final (value, carryOverEnabled) = result;

    await BudgetService.setCategoryBudget(category, value, userId: AppScope.activeUserId);
    await BudgetService.setCategoryBudgetCarryOver(category, carryOverEnabled,
        userId: AppScope.activeUserId);
    await _load();
  }

  Future<void> _show503020() async {
    final userId = AppScope.activeUserId;
    final transactions = await _database.getTransactions(userId: userId);
    if (!mounted) return;
    final cap = await showDialog<int>(
      context: context,
      builder: (_) => Rule503020Dialog(
          transactions: transactions, month: widget.month),
    );
    if (cap == null) return;
    await BudgetService.setGlobalBudget(cap / 100, userId: userId);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final globalRemaining = _globalBudget - _totalExpenses;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(TenaSpacing.lg),
          children: [
            BudgetModeSelector(onChanged: () => setState(() {})),
            const SizedBox(height: TenaSpacing.md),
            if (AppearanceService.instance.budgetMode == 'simple')
              SimpleBudgetView(
                  cap: budgetCap(_globalBudget, _categoryBudgets),
                  spent: _totalExpenses),
            if (AppearanceService.instance.budgetMode == 'envelopes')
              EnvelopesView(
                  global: _globalBudget,
                  budgets: _categoryBudgets,
                  spent: _categorySpent,
                  onEdit: _editCategoryBudget),
            if (AppearanceService.instance.budgetMode != 'detail')
              OutlinedButton(
                  onPressed: _editGlobalBudget,
                  child: const Text('Budget global'))
            else ...[
            // La situation en une phrase.
            if (budgetSentence({
              for (final c in _categories) c: _categorySpent(c)
            }, _categoryBudgets)
                case final sentence?) ...[
              TenaCard(
                child: Text(PrivacyService.mask(sentence),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              const SizedBox(height: TenaSpacing.md),
            ],
            // En-tête repliable sur téléphone : le titre et le bouton côte à
            // côte débordaient sous 420 px de large.
            LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 420;

                final title = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Budget', style: TenaLabels.title),
                    const SizedBox(height: TenaSpacing.xs),
                    Text(
                      '${_monthName()} — contrôle ton budget mensuel.',
                      style: TenaLabels.subtitle,
                    ),
                  ],
                );

                final action = Wrap(
                  spacing: TenaSpacing.sm,
                  runSpacing: TenaSpacing.sm,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _editGlobalBudget,
                      icon: const Icon(Icons.tune_rounded, size: 18),
                      label: const Text('Budget global'),
                    ),
                    OutlinedButton(
                      onPressed: _show503020,
                      child: const Text('50/30/20'),
                    ),
                  ],
                );

                if (compact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      title,
                      const SizedBox(height: TenaSpacing.md),
                      action,
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: title),
                    const SizedBox(width: TenaSpacing.lg),
                    action,
                  ],
                );
              },
            ),

            const SizedBox(height: TenaSpacing.xl),

            _globalBudgetCard(globalRemaining),

            const SizedBox(height: TenaSpacing.xxl),

            const TenaSectionTitle(
              title: 'Budgets par catégorie',
              subtitle: 'Touche une catégorie pour ajuster son plafond.',
              icon: Icons.category_outlined,
            ),

            const SizedBox(height: TenaSpacing.md),

            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _createBudgetsAutomatically,
                icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                label: const Text('Créer mes budgets automatiquement'),
              ),
            ),

            const SizedBox(height: TenaSpacing.md),

            ..._categories.map(_categoryCard),

            const SizedBox(height: TenaSpacing.xxl),

            PeriodBudgetsSection(
              categories: _categories,
              transactions: _transactions,
            ),
            ],
          ],
        ),
      ),
    );
  }

  /// Carte récapitulative du budget global.
  Widget _globalBudgetCard(double remaining) {
    // Sans budget défini, la carte doit inciter à le créer plutôt que
    // d'afficher une barre vide qui ne veut rien dire.
    if (_globalBudget <= 0) {
      return TenaCard(
        padding: const EdgeInsets.all(TenaSpacing.xl),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: TenaColors.gold.withValues(alpha: 0.12),
                borderRadius: TenaRadius.md,
              ),
              child: Icon(
                Icons.account_balance_wallet_outlined,
                color: TenaColors.gold,
              ),
            ),
            const SizedBox(width: TenaSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Aucun budget global',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Fixe un plafond mensuel pour suivre ta consommation et '
                    'recevoir des alertes.',
                    style: TextStyle(
                      fontSize: 13,
                      color: TenaColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final overBudget = remaining < 0;

    return TenaCard(
      highlighted: overBudget,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('BUDGET GLOBAL', style: TenaLabels.overline),
          const SizedBox(height: TenaSpacing.md),
          TenaAmountRow(
            label: 'Dépensé',
            value: tenaMoney(_totalExpenses),
            suffix: '/ ${tenaMoney(_globalBudget)}',
            emphasize: true,
            valueColor: overBudget
                ? TenaColors.danger
                : TenaColors.textPrimary,
          ),
          const SizedBox(height: TenaSpacing.lg),
          TenaProgressBar(
            value: _totalExpenses,
            total: _globalBudget,
            height: 12,
          ),
          const SizedBox(height: TenaSpacing.md),
          Row(
            children: [
              Icon(
                overBudget
                    ? Icons.warning_amber_rounded
                    : Icons.check_circle_outline,
                size: 16,
                color: overBudget
                    ? TenaColors.danger
                    : TenaColors.success,
              ),
              const SizedBox(width: TenaSpacing.sm),
              Expanded(
                child: Text(
                  overBudget
                      ? 'Dépassement de ${tenaMoney(-remaining)}'
                      : 'Il reste ${tenaMoney(remaining)} pour ce mois',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: overBudget
                        ? TenaColors.danger
                        : TenaColors.success,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Carte d'une catégorie : toute la surface est cliquable pour éditer le
  /// budget, l'icône d'édition étant difficile à toucher sur petit écran.
  Widget _categoryCard(String category) {
    final budget = _categoryBudgets[category] ?? 0;
    final spent = _categorySpent(category);
    final remaining = budget - spent;
    final overBudget = budget > 0 && remaining < 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: TenaSpacing.md),
      child: TenaCard(
        highlighted: overBudget,
        onTap: () => _editCategoryBudget(category),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_categoryCarryOver[category] ?? false) ...[
                  const SizedBox(width: TenaSpacing.sm),
                  Tooltip(
                    message: 'Le solde non dépensé se reporte sur le mois suivant',
                    child: Icon(
                      Icons.repeat_rounded,
                      size: 16,
                      color: TenaColors.textTertiary,
                    ),
                  ),
                ],
                const SizedBox(width: TenaSpacing.sm),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: TenaColors.textTertiary,
                ),
              ],
            ),
            const SizedBox(height: TenaSpacing.md),
            TenaAmountRow(
              label: 'Dépensé',
              value: tenaMoney(spent),
              suffix: budget > 0 ? '/ ${tenaMoney(budget)}' : null,
            ),
            const SizedBox(height: TenaSpacing.md),
            if (budget > 0) ...[
              TenaProgressBar(value: spent, total: budget),
              const SizedBox(height: TenaSpacing.md),
            ],
            Text(
              budget <= 0
                  ? 'Aucun budget — touche pour en définir un'
                  : remaining >= 0
                  ? 'Il reste ${tenaMoney(remaining)}'
                  : 'Dépassement de ${tenaMoney(-remaining)}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: budget <= 0
                    ? TenaColors.textTertiary
                    : overBudget
                    ? TenaColors.danger
                    : TenaColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
