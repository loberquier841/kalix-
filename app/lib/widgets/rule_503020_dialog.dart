import 'package:flutter/material.dart';

import '../models/money.dart';
import '../models/transaction.dart';
import '../services/budget_rule.dart';

/// Montre les trois enveloppes. Renvoie le plafond de dépenses en centimes
/// (80 % des revenus) si la personne choisit de l'appliquer.
class Rule503020Dialog extends StatefulWidget {
  final List<Transaction> transactions;
  final DateTime month;
  const Rule503020Dialog(
      {super.key, required this.transactions, required this.month});

  @override
  State<Rule503020Dialog> createState() => _Rule503020DialogState();
}

class _Rule503020DialogState extends State<Rule503020Dialog> {
  late final _income = TextEditingController(text: _received());

  String _received() {
    final cents = widget.transactions
        .where((t) =>
            !t.isDeleted &&
            t.type == TransactionType.income &&
            t.date.year == widget.month.year &&
            t.date.month == widget.month.month)
        .fold<int>(0, (s, t) => s + t.amountCents.abs());
    return cents == 0 ? '' : (cents / 100).toStringAsFixed(2);
  }

  @override
  void dispose() {
    _income.dispose();
    super.dispose();
  }

  String _euros(int cents) =>
      Money.fromCents(cents).format(symbol: true, group: true);

  @override
  Widget build(BuildContext context) {
    final cents = ((double.tryParse(_income.text
                    .replaceAll(',', '.')
                    .replaceAll(' ', '')) ??
                0) *
            100)
        .round();
    final r = rule503020(cents, widget.transactions, widget.month);
    return AlertDialog(
      title: const Text('Méthode 50/30/20'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _income,
              onChanged: (_) => setState(() {}),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration:
                  const InputDecoration(labelText: 'Revenus du mois (€)'),
            ),
            const SizedBox(height: 16),
            Text('Indispensable (50 %) : ${_euros(r.needsSpent)} '
                'sur ${_euros(r.needsTarget)}'),
            Text('Envies (30 %) : ${_euros(r.wantsSpent)} '
                'sur ${_euros(r.wantsTarget)}'),
            Text('Épargne (20 %) : ${_euros(r.savingsTarget)} à mettre de côté'),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Fermer')),
        FilledButton(
          onPressed: cents > 0
              ? () => Navigator.of(context)
                  .pop(r.needsTarget + r.wantsTarget)
              : null,
          child: const Text('Utiliser comme plafond'),
        ),
      ],
    );
  }
}
