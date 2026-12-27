import '../services/category_learning.dart';
import '../models/money.dart';
import 'package:kalix/services/privacy_service.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/transaction.dart';
import '../services/app_scope.dart';
import '../services/database_service.dart';
import '../services/recurring_expense_service.dart';
import '../services/report_service.dart';
import '../theme/tena_theme.dart';
import '../widgets/finance_chart.dart';
import '../widgets/tena_card.dart';

/// Rapports mensuels réels (LOT 9) — calculés depuis les transactions SQLite.
///
/// Aucune donnée n'est inventée : les totaux, catégories et le graphique
/// proviennent uniquement des transactions enregistrées localement.
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  static const _monthNames = [
    'janv.',
    'févr.',
    'mars',
    'avr.',
    'mai',
    'juin',
    'juil.',
    'août',
    'sept.',
    'oct.',
    'nov.',
    'déc.',
  ];

  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  PeriodReport? _report;
  List<Transaction> _transactions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    final userId = AppScope.activeUserId;
    final transactions = await DatabaseService.instance.getTransactions(
      userId: userId,
      includeDeleted: false,
    );

    final previous = DateTime(_month.year, _month.month - 1);
    final previousTransactions = transactions.where((t) {
      return t.date.year == previous.year && t.date.month == previous.month;
    });

    double previousExpenses = 0;
    double previousIncome = 0;

    for (final transaction in previousTransactions) {
      if (transaction.type == TransactionType.expense) {
        previousExpenses += transaction.amount;
      } else if (transaction.type == TransactionType.income) {
        previousIncome += transaction.amount;
      }
    }

    final parents = parentNames(await DatabaseService.instance
        .getCategories(userId: AppScope.activeUserId));

    final report = ReportService.build(
      parents: parents,
      month: _month,
      transactions: transactions,
      previousExpenses: previousExpenses,
      previousIncome: previousIncome,
      comparedMonths: 2,
    );

    if (!mounted) return;

    setState(() {
      _transactions = transactions;
      _report = report;
      _loading = false;
    });
  }

  void _changeMonth(int offset) {
    setState(() {
      _month = DateTime(_month.year, _month.month + offset);
    });
    _load();
  }

  String _monthTitle(DateTime month) {
    return '${_monthNames[month.month - 1]} ${month.year}';
  }

  String _monthLabel(DateTime month) {
    final year = month.year.toString().substring(2);
    return '${_monthNames[month.month - 1]} $year';
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;

    return Scaffold(
      appBar: AppBar(title: const Text('Rapports')),
      body: Padding(
        padding: const EdgeInsets.all(TenaSpacing.lg),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : report == null
            ? const Center(child: Text('Aucune donnée.'))
            : ListView(
                children: [
                  _monthSelector(),
                  const SizedBox(height: TenaSpacing.md),
                  _summaryCard(report),
                  const SizedBox(height: TenaSpacing.md),
                  _historyCard(),
                  const SizedBox(height: TenaSpacing.md),
                  _categoriesCard(report),
                  const SizedBox(height: TenaSpacing.md),
                  _recurringCard(),
                ],
              ),
      ),
    );
  }

  Widget _monthSelector() {
    return Row(
      children: [
        IconButton(
          tooltip: 'Mois précédent',
          onPressed: () => _changeMonth(-1),
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Text(
            _monthTitle(_month),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Mois suivant',
          onPressed: () => _changeMonth(1),
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }

  Widget _summaryCard(PeriodReport report) {
    return TenaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bilan ${_monthTitle(report.month)}',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: TenaSpacing.sm),
          _row('Revenus', report.income, TenaColors.success),
          _row('Dépenses', report.expenses, TenaColors.danger),
          _row('Solde', report.balance, TenaColors.gold),
          _row(
            'Taux d’épargne',
            report.savingsRate * 100,
            TenaColors.info,
            suffix: '%',
          ),
          _row(
            'Dépense moyenne/jour',
            report.averageDailyExpense,
            TenaColors.textSecondary,
          ),
          if (report.expensesVariation != null)
            _row(
              'Variation dépenses vs mois préc.',
              report.expensesVariation! * 100,
              report.expensesVariation! >= 0
                  ? TenaColors.danger
                  : TenaColors.success,
              suffix: '%',
            ),
        ],
      ),
    );
  }

  Widget _historyCard() {
    final history = ReportService.monthlyTotals(
      transactions: _transactions,
      endMonth: _month,
    );

    final incomeSpots = <FlSpot>[];
    final expenseSpots = <FlSpot>[];
    final labels = <String>[];

    for (var index = 0; index < history.length; index++) {
      final totals = history[index];
      incomeSpots.add(FlSpot(index.toDouble(), totals.income));
      expenseSpots.add(FlSpot(index.toDouble(), totals.expenses));
      labels.add(_monthLabel(totals.month));
    }

    final hasData = history.any((m) => m.income > 0 || m.expenses > 0);

    return TenaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!hasData)
            Padding(
              padding: EdgeInsets.only(bottom: TenaSpacing.sm),
              child: Text(
                'Aucune donnée sur les 12 derniers mois : le graphique '
                'se remplira avec les transactions réelles.',
                style: TextStyle(
                  color: TenaColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ),
          FinanceChart(
            income: incomeSpots,
            expenses: expenseSpots,
            labels: labels,
            height: 220,
          ),
        ],
      ),
    );
  }

  Widget _categoriesCard(PeriodReport report) {
    return TenaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Top catégories',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: TenaSpacing.sm),
          if (report.topCategories.isEmpty)
            Text(
              'Aucune dépense ce mois.',
              style: TextStyle(
                color: TenaColors.textSecondary,
                fontSize: 12,
              ),
            )
          else
            ...report.topCategories.map(
              (category) => Padding(
                padding: const EdgeInsets.symmetric(vertical: TenaSpacing.xs),
                child: Row(
                  children: [
                    Expanded(child: Text(category.category)),
                    Text(
                      PrivacyService.mask('${category.total.toStringAsFixed(2).replaceAll('.', ',')} ${Money.symbol} '
                      '(${(category.share * 100).round()}%)'),
                      style: TextStyle(
                        color: TenaColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _recurringCard() {
    final monthEnd = DateTime(_month.year, _month.month + 1, 0, 23, 59, 59);
    final recurring = RecurringExpenseService.detect(
      _transactions,
      now: monthEnd,
    );

    final total = recurring.fold<double>(
      0,
      (sum, item) => sum + item.monthlyCost,
    );

    return TenaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Dépenses récurrentes',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: TenaSpacing.xs),
          Text(
            'Détectées parmi les transactions réelles des 12 derniers mois. '
            'Aucun abonnement n’est inventé.',
            style: TextStyle(
              color: TenaColors.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: TenaSpacing.md),
          if (recurring.isEmpty)
            Text(
              'Aucune dépense récurrente détectée pour le moment.',
              style: TextStyle(
                color: TenaColors.textSecondary,
                fontSize: 12.5,
              ),
            )
          else ...[
            ...recurring.map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: TenaSpacing.sm,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${item.frequency.label} • ${item.category} • '
                            '${item.occurrences} occurrences',
                            style: TextStyle(
                              color: TenaColors.textTertiary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: TenaSpacing.md),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          PrivacyService.mask('${item.monthlyCost.toStringAsFixed(2).replaceAll('.', ',')} ${Money.symbol}/mois'),
                          style: TextStyle(
                            color: TenaColors.gold,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          PrivacyService.mask('${item.amount.toStringAsFixed(2).replaceAll('.', ',')} ${Money.symbol} par '
                          'prélèvement'),
                          style: TextStyle(
                            color: TenaColors.textTertiary,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: TenaSpacing.xl),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Total récurrent estimé',
                    style: TextStyle(
                      color: TenaColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ),
                Text(
                  PrivacyService.mask('${total.toStringAsFixed(2).replaceAll('.', ',')} ${Money.symbol}/mois'),
                  style: TextStyle(
                    color: TenaColors.gold,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(
    String label,
    double value,
    Color color, {
    String? suffix,
  }) {
    final text = suffix == '%'
        ? '${value.toStringAsFixed(1).replaceAll('.', ',')} %'
        : PrivacyService.mask('${value.toStringAsFixed(2).replaceAll('.', ',')} ${Money.symbol}');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: TenaColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Text(
            text,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
