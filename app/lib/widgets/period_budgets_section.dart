import 'package:kalix/services/privacy_service.dart';
import 'package:flutter/material.dart';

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
    final result = await showDialog<(String, BudgetPeriod, int)>(
      context: context,
      builder: (_) => _PeriodBudgetDialog(categories: widget.categories),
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
          subtitle: 'Des plafonds en plus du budget mensuel, sur la période en cours.',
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
                  title: Text('${budget.category} ${budget.period.label}'),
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

  const _PeriodBudgetDialog({required this.categories});

  @override
  State<_PeriodBudgetDialog> createState() => _PeriodBudgetDialogState();
}

class _PeriodBudgetDialogState extends State<_PeriodBudgetDialog> {
  late String _category = widget.categories.first;
  BudgetPeriod _period = BudgetPeriod.weekly;
  final _amount = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _submit() {
    final cents = Money.tryParseToCents(_amount.text.trim());
    if (cents == null || cents <= 0) {
      setState(() => _error = 'Entre un montant valide.');
      return;
    }
    Navigator.pop(context, (_category, _period, cents));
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
              decoration: const InputDecoration(labelText: 'Catégorie'),
              items: [
                for (final category in widget.categories)
                  DropdownMenuItem(
                    value: category,
                    child: Text(category, overflow: TextOverflow.ellipsis),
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
              onChanged: (value) => _period = value ?? _period,
            ),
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
