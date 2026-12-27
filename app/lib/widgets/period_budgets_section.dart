import 'package:kalix/services/privacy_service.dart';
import 'package:flutter/material.dart';

import '../models/account.dart';
import '../models/date_text.dart';
import '../models/money.dart';
import '../models/period_budget.dart';
import '../models/transaction.dart';
import '../services/app_scope.dart';
import '../services/database_service.dart';
import '../theme/tena_theme.dart';
import 'tena_card.dart';

/// Section « Semaine et année » de la page Budget.
class PeriodBudgetsSection extends StatefulWidget {
  final List<String> categories;
  final List<Transaction> transactions;

  const PeriodBudgetsSection({
    super.key,
    required this.categories,
    required this.transactions,
  });

  @override
  State<PeriodBudgetsSection> createState() => _PeriodBudgetsSectionState();
}

class _PeriodBudgetsSectionState extends State<PeriodBudgetsSection> {
  List<PeriodBudget> _budgets = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final budgets = await DatabaseService.instance
        .getPeriodBudgets(userId: AppScope.activeUserId);
    if (mounted) setState(() => _budgets = budgets);
  }

  static String _euros(int cents) =>
      PrivacyService.mask('${(cents / 100).toStringAsFixed(2).replaceAll('.', ',')} ${Money.symbol}');

  Future<void> _add() async {
    final accounts = await DatabaseService.instance
        .getAccounts(userId: AppScope.activeUserId);
    if (!mounted) return;
    final result = await showDialog<(String, BudgetPeriod, int)>(
      context: context,
      builder: (_) => _PeriodBudgetDialog(
        categories: widget.categories,
        accounts: accounts,
        projects: {for (final t in widget.transactions) ...t.tags}.toList()
          ..sort(),
      ),
    );
    if (result == null) return;
    await DatabaseService.instance.setPeriodBudget(
        result.$1, result.$2, result.$3,
        userId: AppScope.activeUserId);
    await _load();
  }

  Future<void> _delete(PeriodBudget budget) async {
    await DatabaseService.instance
        .deletePeriodBudget(budget.id, userId: AppScope.activeUserId);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TenaSectionTitle(
          title: 'Semaine et année',
          subtitle: 'Des plafonds en plus du budget mensuel : par catégorie, '
              'compte ou projet, sur la semaine, l’année ou une durée choisie.',
          icon: Icons.date_range_outlined,
        ),
        const SizedBox(height: TenaSpacing.md),
        for (final budget in _budgets)
          Padding(
            padding: const EdgeInsets.only(bottom: TenaSpacing.sm),
            child: TenaCard(
              child: Material(
                type: MaterialType.transparency,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(budget.customRange == null
                      ? '${budget.title} ${budget.period.label}'
                      : '${budget.title}, du ${DateText.day(budget.customRange!.$1)} '
                          '(${budget.customRange!.$2} jours)'),
                  subtitle: _progress(budget, now),
                  trailing: IconButton(
                    tooltip: 'Supprimer ce plafond',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(budget),
                  ),
                ),
              ),
            ),
          ),
        OutlinedButton.icon(
          onPressed: widget.categories.isEmpty ? null : _add,
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Ajouter un plafond'),
        ),
      ],
    );
  }

  Widget _progress(PeriodBudget budget, DateTime now) {
    final spent = budget.spentCents(widget.transactions, now);
    final over = spent > budget.amountCents;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_euros(spent)} sur ${_euros(budget.amountCents)} ${budget.period.currentLabel}'
          '${over ? ' — dépassé' : ''}',
          style: over ? const TextStyle(color: TenaColors.danger) : null,
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: (spent / budget.amountCents).clamp(0.0, 1.0),
          color: over ? TenaColors.danger : TenaColors.gold,
        ),
      ],
    );
  }
}

class _PeriodBudgetDialog extends StatefulWidget {
  final List<String> categories;
  final List<Account> accounts;
  final List<String> projects;

  const _PeriodBudgetDialog({
    required this.categories,
    required this.accounts,
    required this.projects,
  });

  @override
  State<_PeriodBudgetDialog> createState() => _PeriodBudgetDialogState();
}

class _PeriodBudgetDialogState extends State<_PeriodBudgetDialog> {
  late String _category = widget.categories.first;
  DateTime _start = DateTime.now();
  final _days = TextEditingController(text: '30');
  BudgetPeriod _period = BudgetPeriod.weekly;
  final _amount = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _days.dispose();
    super.dispose();
  }

  void _submit() {
    final cents = Money.tryParseToCents(_amount.text.trim());
    if (cents == null || cents <= 0) {
      setState(() => _error = 'Entre un montant valide.');
      return;
    }
    var scope = _category;
    if (_period == BudgetPeriod.custom) {
      final days = int.tryParse(_days.text.trim());
      if (days == null || days < 1 || days > 3660) {
        setState(() => _error = 'Indique une durée en jours.');
        return;
      }
      final d = '${_start.year}-${_start.month.toString().padLeft(2, '0')}-'
          '${_start.day.toString().padLeft(2, '0')}';
      scope = '@du:$d:$days|$scope';
    }
    Navigator.pop(context, (scope, _period, cents));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nouveau plafond'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Porte sur'),
              items: [
                for (final category in widget.categories)
                  DropdownMenuItem(
                    value: category,
                    child: Text(category, overflow: TextOverflow.ellipsis),
                  ),
                for (final a in widget.accounts)
                  DropdownMenuItem(
                    value: '@compte:${a.id}:${a.name}',
                    child: Text('Compte ${a.name}',
                        overflow: TextOverflow.ellipsis),
                  ),
                for (final tag in widget.projects)
                  DropdownMenuItem(
                    value: '@projet:$tag',
                    child: Text('Projet $tag', overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) => _category = value ?? _category,
            ),
            DropdownButtonFormField<BudgetPeriod>(
              isExpanded: true,
              initialValue: _period,
              decoration: const InputDecoration(labelText: 'Période'),
              items: [
                for (final period in BudgetPeriod.values)
                  DropdownMenuItem(value: period, child: Text(period.label)),
              ],
              onChanged: (value) =>
                  setState(() => _period = value ?? _period),
            ),
            if (_period == BudgetPeriod.custom) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Début'),
                subtitle: Text(DateText.day(_start)),
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _start,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (d != null) setState(() => _start = d);
                },
              ),
              TextField(
                controller: _days,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Durée (jours)'),
              ),
            ],
            TextField(
              controller: _amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Plafond',
                suffixText: '${Money.symbol}',
                errorText: _error,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Enregistrer')),
      ],
    );
  }
}
