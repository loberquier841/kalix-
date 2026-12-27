import 'package:flutter/material.dart';

import '../models/money.dart';
import '../services/appearance_service.dart';

/// Les trois façons de lire le même budget.
const budgetModes = {
  'simple': ('Simple', 'Un seul chiffre : ce qu’il reste à dépenser.'),
  'detail': ('Détaillé', 'Chaque catégorie, avec son budget et ses dépenses.'),
  'envelopes': ('Enveloppes', 'Une somme réservée par catégorie, à répartir.'),
};

class BudgetModeSelector extends StatelessWidget {
  final VoidCallback? onChanged;
  const BudgetModeSelector({super.key, this.onChanged});

  @override
  Widget build(BuildContext context) {
    final appearance = AppearanceService.instance;
    return ListenableBuilder(
      listenable: appearance,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final mode in budgetModes.entries)
              ChoiceChip(
                label: Text(mode.value.$1),
                selected: appearance.budgetMode == mode.key,
                onSelected: (_) async {
                  await appearance.setBudgetMode(mode.key);
                  onChanged?.call();
                },
              ),
          ]),
          const SizedBox(height: 6),
          Text(budgetModes[appearance.budgetMode]!.$2),
        ],
      ),
    );
  }
}

/// Plafond retenu : le budget global, sinon la somme des catégories.
double budgetCap(double global, Map<String, double> categories) =>
    global > 0 ? global : categories.values.fold(0.0, (a, b) => a + b);

class SimpleBudgetView extends StatelessWidget {
  final double cap, spent;
  const SimpleBudgetView({super.key, required this.cap, required this.spent});

  @override
  Widget build(BuildContext context) {
    final left = cap - spent;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(children: [
        Text(
            cap <= 0
                ? 'Fixe un budget global pour voir ce qu’il reste.'
                : left >= 0
                    ? 'Il te reste à dépenser'
                    : 'Budget dépassé de',
            textAlign: TextAlign.center),
        if (cap > 0)
          FittedBox(
            child: Text(
                Money.fromCents((left.abs() * 100).round())
                    .format(symbol: true, group: true),
                style: const TextStyle(
                    fontSize: 44, fontWeight: FontWeight.w800)),
          ),
      ]),
    );
  }
}

class EnvelopesView extends StatelessWidget {
  final double global;
  final Map<String, double> budgets;
  final double Function(String) spent;
  final void Function(String) onEdit;
  const EnvelopesView({
    super.key,
    required this.global,
    required this.budgets,
    required this.spent,
    required this.onEdit,
  });

  String _money(double v) =>
      Money.fromCents((v * 100).round()).format(symbol: true, group: true);

  @override
  Widget build(BuildContext context) {
    final filled = budgets.entries.where((e) => e.value > 0).toList();
    final assigned = filled.fold(0.0, (s, e) => s + e.value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (global > 0)
          Text(global - assigned >= 0
              ? 'À répartir : ${_money(global - assigned)}'
              : 'Réparti en trop : ${_money(assigned - global)}'),
        if (filled.isEmpty)
          const Text('Aucune enveloppe. Passe en mode détaillé pour en créer.'),
        for (final e in filled)
          Card(
            child: InkWell(
              onTap: () => onEdit(e.key),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.key,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${_money(e.value - spent(e.key))} restants '
                          'sur ${_money(e.value)}'),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                          value: (spent(e.key) / e.value).clamp(0.0, 1.0)),
                    ]),
              ),
            ),
          ),
      ],
    );
  }
}
