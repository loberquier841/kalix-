import 'score_curve.dart';
import 'package:flutter/material.dart';

import '../theme/tena_theme.dart';

import '../models/finance_entry.dart';
import '../models/money.dart';
import '../models/recurring_transaction.dart';
import '../models/transaction.dart';
import '../services/app_scope.dart';
import '../services/database_service.dart';
import '../services/financial_score.dart';
import '../services/goal_service.dart';
import '../services/health_rules.dart';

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
  MonthOutlook? _outlook;
  List<OldSubscription> _old = const [];
  List<({DateTime month, int total})> _history = const [];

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
    final transactions = await db.getTransactions(userId: user);
    final balances = await db.getAccountBalances(userId: user);
    final available = balances.isEmpty
        ? null
        : balances
            .where((b) => !b.account.isDebt)
            .fold<int>(0, (sum, b) => sum + b.balanceCents);
    final score = FinancialScore.compute(
      transactions: transactions,
      debtCents: debts,
      monthlyBudgets: budgets,
      now: now,
      availableCents: available,
    );
    final allRules = await db.getRecurringTransactions(userId: user);
    final savings = (await GoalService.getGoals(userId: user))
        .where((g) => g.savedCents < g.targetCents)
        .fold<int>(0, (sum, g) => sum + (g.recurringAmountCents ?? 0));
    final rules = [
      for (final r in allRules)
        if (r.isActive && r.type == TransactionType.expense) r
    ];
    if (mounted) {
      setState(() {
        _outlook = available == null
            ? null
            : monthOutlook(
                availableCents: available,
                rules: allRules,
                monthlySavingsCents: savings,
                now: now);
        _old = forgottenSubscriptions(transactions: transactions, now: now);
        _history = FinancialScore.history(
            transactions: transactions,
            debtCents: debts,
            monthlyBudgets: budgets,
            now: now);
        _score = score;
        _rules = rules;
      });
    }
  }

  void _howToCancel(String name) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Résilier $name'),
        content: const Text(
            '1. Cherche « résilier » dans ton compte sur le site ou '
            'l’application du service.\n'
            '2. Sinon, écris au service client et garde la réponse.\n'
            '3. Abonnement pris sur téléphone : réglages de l’App Store ou de '
            'Google Play, rubrique Abonnements.\n'
            '4. Vérifie le mois suivant que rien n’est prélevé.\n\n'
            'KALIX ne résilie rien à ta place.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Fermer')),
        ],
      ),
    );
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
    final outlook = _outlook;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (outlook != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Tu peux dépenser sans risque',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  Text(_euros(outlook.safeCents),
                      style: const TextStyle(
                          fontSize: 32, fontWeight: FontWeight.bold)),
                  Text('Déjà retirés : ${_euros(outlook.upcomingCents)} prévus '
                      'ce mois-ci, ${_euros(outlook.savingsCents)} pour tes '
                      'objectifs, ${_euros(outlook.marginCents)} de marge.'),
                  const SizedBox(height: 8),
                  Text('Solde estimé en fin de mois : '
                      '${_euros(outlook.endBalanceCents)}'),
                  if (outlook.overdraftOn case final day?)
                    Text('Découvert probable vers le ${day.day}/${day.month}.',
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontWeight: FontWeight.w700)),
                  const Text('Estimation d’après tes opérations récurrentes, '
                      'pas une garantie.'),
                ],
              ),
            ),
          ),
        if (_old.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Abonnements probablement oubliés',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const Text('Même prix chaque mois depuis longtemps. '
                      'Les utilises-tu encore ?'),
                  for (final s in _old)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(s.name),
                      subtitle: Text('${_euros(s.amountCents)} par mois depuis '
                          '${s.months} mois'),
                      trailing: TextButton(
                        onPressed: () => _howToCancel(s.name),
                        child: const Text('Résilier'),
                      ),
                    ),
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
                const Text('Santé financière',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                if (score == null)
                  const Text(
                      'Saisis au moins un revenu pour obtenir une note.')
                else ...[
                  Text('${score.total} / 100',
                      style: const TextStyle(
                          fontSize: 32, fontWeight: FontWeight.bold)),
                  LinearProgressIndicator(
                      value: score.total / 100, color: TenaColors.accent2),
                  const SizedBox(height: 8),
                  for (final p in score.parts)
                    Text('${p.label} : ${p.points} sur ${p.max}'),
                  const Text('Calculée sur les trois derniers mois.'),
                  for (final a in score.advice)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(a),
                    ),
                  if (_history.length > 1) ...[
                    ScoreCurve(history: _history),
                    const SizedBox(height: 12),
                    const Text('Évolution',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    Text(_history
                        .map((h) => '${h.month.month}/${h.month.year} : ${h.total}')
                        .join('   ')),
                  ],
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
