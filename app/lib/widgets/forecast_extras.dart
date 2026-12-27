import 'package:flutter/material.dart';

import '../models/finance_entry.dart';
import '../models/money.dart';
import '../models/recurring_transaction.dart';
import '../models/transaction.dart';
import '../services/app_scope.dart';
import '../services/database_service.dart';
import '../services/financial_score.dart';

/// Note de santé financière et simulateur « et si ? », hors ligne.
class ForecastExtras extends StatefulWidget {
  const ForecastExtras({super.key});

  @override
  State<ForecastExtras> createState() => _ForecastExtrasState();
}

class _ForecastExtrasState extends State<ForecastExtras> {
  final _amount = TextEditingController(text: '50');
  final _rate = TextEditingController(text: '0');
  int _months = 12;
  FinancialScore? _score;
  List<RecurringTransaction> _rules = const [];
  final Set<String> _cancelled = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amount.dispose();
    _rate.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = DatabaseService.instance;
    final user = AppScope.activeUserId;
    final now = DateTime.now();
    final debts = (await db.getFinanceEntries(
            userId: user, includeArchived: false))
        .where((e) => e.kind == FinanceEntryKind.liability)
        .fold(0, (sum, e) => sum + e.amountCents);
    final budgets = <String, double>{
      for (final b in await db.getBudgets(userId: user))
        if (b.category != null && !b.isDeleted) b.category!: b.amountCents / 100,
    };
    final score = FinancialScore.compute(
      transactions: await db.getTransactions(userId: user),
      debtCents: debts,
      monthlyBudgets: budgets,
      now: now,
    );
    final rules = [
      for (final r in await db.getRecurringTransactions(userId: user))
        if (r.isActive && r.type == TransactionType.expense) r
    ];
    if (mounted) {
      setState(() {
        _score = score;
        _rules = rules;
      });
    }
  }

  String _euros(int cents) =>
      Money.fromCents(cents).format(symbol: true, group: true);

  @override
  Widget build(BuildContext context) {
    final monthly = ((((double.tryParse(_amount.text.replaceAll(',', '.').replaceAll(' ', '')) ?? 0) * 100).round())) +
        _rules
            .where((r) => _cancelled.contains(r.id))
            .fold<int>(0, (sum, r) => sum + monthlyCostCents(r));
    final rate =
        (double.tryParse(_rate.text.replaceAll(',', '.')) ?? 0) / 100;
    final total = simulateSavings(monthly, _months, yearlyRate: rate);
    final score = _score;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Santé financière',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                if (score == null)
                  const Text(
                      'Saisis au moins un revenu pour obtenir une note.')
                else ...[
                  Text('${score.total} / 100',
                      style: const TextStyle(
                          fontSize: 32, fontWeight: FontWeight.bold)),
                  LinearProgressIndicator(value: score.total / 100),
                  const SizedBox(height: 8),
                  for (final p in score.parts)
                    Text('${p.label} : ${p.points} sur ${p.max}'),
                  const Text('Calculée sur les trois derniers mois.'),
                ],
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Et si ?',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                TextField(
                  controller: _amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      labelText: 'Je mets de côté chaque mois (€)'),
                  onChanged: (_) => setState(() {}),
                ),
                TextField(
                  controller: _rate,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      labelText: 'Intérêt par an (%), facultatif'),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  for (final m in const [6, 12, 24, 60])
                    ChoiceChip(
                      label: Text(m < 12 ? '$m mois' : '${m ~/ 12} an${m > 12 ? 's' : ''}'),
                      selected: _months == m,
                      onSelected: (_) => setState(() => _months = m),
                    ),
                ]),
                for (final r in _rules)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _cancelled.contains(r.id),
                    title: Text('Si j’arrête : ${r.name}'),
                    subtitle: Text('${_euros(monthlyCostCents(r))} par mois'),
                    onChanged: (v) => setState(() => v == true
                        ? _cancelled.add(r.id)
                        : _cancelled.remove(r.id)),
                  ),
                const SizedBox(height: 8),
                Text('Tu aurais ${_euros(total)}',
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
