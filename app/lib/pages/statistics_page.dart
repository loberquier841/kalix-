import 'package:kalix/services/privacy_service.dart';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

import '../models/money.dart';
import '../models/transaction.dart';
import '../services/app_scope.dart';
import '../services/database_service.dart';
import '../services/appearance_service.dart';
import '../services/statistics_service.dart';
import '../theme/tena_app_theme.dart';
import '../theme/tena_theme.dart';
import '../widgets/tena_card.dart';

/// Page Statistiques & Analyses — graphiques interactifs, évolution, répartition, prévisions.
class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  DateTime _selectedMonth = DateTime.now();
  bool _loading = true;

  /// Agrégats exprimés en **centimes entiers** : les valeurs en euros ne sont
  /// produites qu'à l'affichage (voir [Money]).
  Map<String, int> _expenseByCategory = {};
  Map<String, int> _incomeByCategory = {};
  List<FlSpot> _dailyIncome = [];
  List<FlSpot> _dailyExpense = [];
  List<FlSpot> _monthlyIncome = [];
  List<FlSpot> _monthlyExpense = [];
  int _totalIncomeCents = 0;
  int _totalExpenseCents = 0;
  int _txCount = 0;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final userId = AppScope.activeUserId;
      final txs = await DatabaseService.instance.getTransactions(userId: userId, includeDeleted: false);

      if (!mounted) return;

      // Filtrer par mois sélectionné
      final monthTxs = txs.where((t) => t.date.year == _selectedMonth.year && t.date.month == _selectedMonth.month).toList();

      // Calculs — tout est agrégé en centimes entiers.
      final expenseByCat = <String, int>{};
      final incomeByCat = <String, int>{};
      final dailyIncome = <int, int>{};
      final dailyExpense = <int, int>{};

      int totalIncome = 0, totalExpense = 0;

      for (final t in monthTxs) {
        final cat = t.category.isEmpty ? 'Autre' : t.category;
        final amount = t.amountCents;
        final day = t.date.day;

        if (t.type == TransactionType.income) {
          totalIncome += amount;
          incomeByCat[cat] = (incomeByCat[cat] ?? 0) + amount;
          dailyIncome[day] = (dailyIncome[day] ?? 0) + amount;
        } else if (t.type == TransactionType.expense) {
          totalExpense += amount;
          expenseByCat[cat] = (expenseByCat[cat] ?? 0) + amount;
          dailyExpense[day] = (dailyExpense[day] ?? 0) + amount;
        }
      }

      // Historique mensuel (12 derniers mois)
      final monthlyIncome = <int, int>{};
      final monthlyExpense = <int, int>{};
      for (final t in txs) {
        // Clé de mois compacte : `annee * 12 + (mois - 1)`.
        //
        // L'offset de -1 est indispensable : avec `annee * 12 + mois`, le
        // mois de décembre (12) bascule dans l'année suivante au décodage
        // (`cle ~/ 12` et `cle % 12`) et son étiquette devenait « 0/26 » au
        // lieu de « 12/25 ».
        final key = StatisticsService.monthKey(t.date);
        final amount = t.amountCents;
        if (t.type == TransactionType.income) {
          monthlyIncome[key] = (monthlyIncome[key] ?? 0) + amount;
        } else if (t.type == TransactionType.expense) {
          monthlyExpense[key] = (monthlyExpense[key] ?? 0) + amount;
        }
      }

      // Les deux séries partagent la même liste de mois : un mois sans revenu
      // mais avec des dépenses doit apparaître sur l'axe, sinon les courbes
      // sont décalées l'une par rapport à l'autre.
      final allKeys = <int>{...monthlyIncome.keys, ...monthlyExpense.keys}.toList()
        ..sort();
      final last12 = allKeys.length > StatisticsService.historyMonths
          ? allKeys.sublist(allKeys.length - StatisticsService.historyMonths)
          : allKeys;

      setState(() {
        _expenseByCategory = expenseByCat;
        _incomeByCategory = incomeByCat;
        _dailyIncome = dailyIncome.entries.map((e) => FlSpot(e.key.toDouble(), e.value / 100.0)).toList()..sort((a, b) => a.x.compareTo(b.x));
        _dailyExpense = dailyExpense.entries.map((e) => FlSpot(e.key.toDouble(), e.value / 100.0)).toList()..sort((a, b) => a.x.compareTo(b.x));
        _monthlyIncome = last12.map((k) => FlSpot(k.toDouble(), ((monthlyIncome[k] ?? 0) / 100.0).toDouble())).toList();
        _monthlyExpense = last12.map((k) => FlSpot(k.toDouble(), ((monthlyExpense[k] ?? 0) / 100.0).toDouble())).toList();
        _totalIncomeCents = totalIncome;
        _totalExpenseCents = totalExpense;
        _txCount = monthTxs.length;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Formatage monétaire canonique de l'application (centimes → « 1 234,56 € »).
  String _money(int cents) => PrivacyService.mask(Money.fromCents(cents).format(symbol: true, group: true));

  /// Formatage monétaire sans symbole (utilisé sur les axes de graphiques).
  String _moneyAxis(double euros) => PrivacyService.mask(
      Money.fromCents((euros * 100).round()).format(group: true));

  @override
  Widget build(BuildContext context) {
    // Le fond et la barre de titre suivent le thème actif : la page ne force
    // plus une couleur, elle utilise celle du `ThemeData` en place.
    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistiques'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today),
            onPressed: _pickMonth,
            tooltip: 'Changer de mois',
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Vue d\'ensemble'),
            Tab(text: 'Répartition'),
            Tab(text: 'Évolution'),
            Tab(text: 'Détails'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabs,
              children: [
                _overview(),
                _breakdown(),
                _evolution(),
                _details(),
              ],
            ),
    );
  }

  Widget _overview() {
    final balanceCents = _totalIncomeCents - _totalExpenseCents;
    final semantic = context.semanticColors;

    // Taux d'épargne : définition canonique de l'application
    // (`(revenus - dépenses) / revenus`, cf. StatisticsService et
    // ReportService). Un mois déficitaire affiche donc un taux négatif
    // explicite plutôt qu'un 0 % trompeur.
    final savingsRate =
        StatisticsService.savingsRate(_totalIncomeCents, _totalExpenseCents);

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _monthHeader(),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _StatCard(title: 'Revenus', value: _money(_totalIncomeCents), color: semantic.success, icon: Icons.arrow_downward)),
                const SizedBox(width: 12),
                Expanded(child: _StatCard(title: 'Dépenses', value: _money(_totalExpenseCents), color: semantic.danger, icon: Icons.arrow_upward)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _StatCard(title: 'Solde', value: _money(balanceCents), color: balanceCents >= 0 ? semantic.info : semantic.danger, icon: Icons.account_balance_wallet)),
                const SizedBox(width: 12),
                Expanded(child: _StatCard(title: 'Taux d\'épargne', value: '${(savingsRate * 100).toStringAsFixed(1)} %', color: savingsRate >= 0 ? semantic.gold : semantic.danger, icon: Icons.savings)),
              ],
            ),
            const SizedBox(height: 24),
            Text('Évolution quotidienne', style: _sectionTitle(context)),
            const SizedBox(height: 12),
            TenaCard(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                height: 250,
                child: LineChart(
                  LineChartData(
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: _gridInterval(),
                      getDrawingHorizontalLine: (line) => FlLine(
                        color: Theme.of(context).colorScheme.outlineVariant,
                        strokeWidth: 1,
                      ),
                    ),
                    titlesData: FlTitlesData(
                      leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 50, getTitlesWidget: (v, _) => Text(_moneyAxis(v), style: _axisStyle(context)))),
                      bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, getTitlesWidget: (v, _) => Text('J${v.toInt()}', style: _axisStyle(context)))),
                      topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    ),
                    borderData: FlBorderData(show: false),
                    lineBarsData: [
                      LineChartBarData(spots: _dailyIncome, isCurved: true, preventCurveOverShooting: true, color: semantic.success, barWidth: 2, dotData: FlDotData(show: false), belowBarData: BarAreaData(show: true, color: semantic.success.withValues(alpha: 0.12))),
                      LineChartBarData(spots: _dailyExpense, isCurved: true, preventCurveOverShooting: true, color: semantic.danger, barWidth: 2, dotData: FlDotData(show: false), belowBarData: BarAreaData(show: true, color: semantic.danger.withValues(alpha: 0.12))),
                    ],
                    minX: 1, maxX: _daysInMonth(_selectedMonth).toDouble(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _LegendItem(color: semantic.success, label: 'Revenus')),
                Expanded(child: _LegendItem(color: semantic.danger, label: 'Dépenses')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Style de titre de section, aligné sur la couleur de texte du thème actif.
  static TextStyle _sectionTitle(BuildContext context) {
    return TenaLabels.titleLarge.copyWith(
      color: Theme.of(context).colorScheme.onSurface,
    );
  }

  /// Style des libellés d'axe : lisible sur les deux thèmes.
  static TextStyle _axisStyle(BuildContext context) {
    return TextStyle(
      fontSize: 10,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }

  /// Intervalle de la grille horizontale.
  ///
  /// Un intervalle nul ou négatif ferait planter le graphique : sans donnée,
  /// on retombe sur une valeur neutre.
  double _gridInterval() {
    final total = (_totalIncomeCents + _totalExpenseCents) / 100.0;

    if (total <= 0) return 10;

    return total / 5;
  }

  Widget _breakdown() {
    final expenseEntries = _expenseByCategory.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final incomeEntries = _incomeByCategory.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _monthHeader(),
            const SizedBox(height: 16),
            if (expenseEntries.isNotEmpty) ...[
              Text('Dépenses par catégorie', style: TenaLabels.titleLarge),
              const SizedBox(height: 12),
              if (AppearanceService.instance.chart == 'bars')
                _bars(expenseEntries, _totalExpenseCents)
              else
              TenaCard(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  height: 280,
                  child: PieChart(
                    PieChartData(
                      sections: expenseEntries.map((e) {
                        // Part de la catégorie dans le total des dépenses :
                        // le calcul passe par [StatisticsService.share] pour
                        // rester défini même quand le total est nul.
                        final pct =
                            StatisticsService.share(e.value.toDouble(), _totalExpenseCents.toDouble()) * 100;
                        return PieChartSectionData(
                          value: e.value.toDouble(),
                          title: '${pct.toStringAsFixed(1)} %',
                          color: _categoryColor(e.key),
                          radius: 60,
                          titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
                        );
                      }).toList(),
                      sectionsSpace: 2,
                      centerSpaceRadius: 40,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: expenseEntries.map((e) => _CategoryChip(label: e.key, value: _money(e.value), color: _categoryColor(e.key))).toList(),
              ),
              const SizedBox(height: 24),
            ],
            if (incomeEntries.isNotEmpty) ...[
              Text('Revenus par catégorie', style: TenaLabels.titleLarge),
              const SizedBox(height: 12),
              if (AppearanceService.instance.chart == 'bars')
                _bars(incomeEntries, _totalIncomeCents)
              else
              TenaCard(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  height: 200,
                  child: PieChart(
                    PieChartData(
                      sections: incomeEntries.map((e) {
                        final pct =
                            StatisticsService.share(e.value.toDouble(), _totalIncomeCents.toDouble()) * 100;
                        return PieChartSectionData(
                          value: e.value.toDouble(),
                          title: '${pct.toStringAsFixed(1)} %',
                          color: _categoryColor(e.key),
                          radius: 60,
                          titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
                        );
                      }).toList(),
                      sectionsSpace: 2,
                      centerSpaceRadius: 40,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: incomeEntries.map((e) => _CategoryChip(label: e.key, value: _money(e.value), color: _categoryColor(e.key))).toList(),
              ),
            ],
            if (expenseEntries.isEmpty && incomeEntries.isEmpty) ...[
              const SizedBox(height: 40),
              Center(
                child: Column(
                  children: [
                    Icon(Icons.pie_chart_outline, size: 64, color: Theme.of(context).colorScheme.outline),
                    const SizedBox(height: 16),
                    const Text('Aucune donnée pour ce mois', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _evolution() {
    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _monthHeader(),
            const SizedBox(height: 16),
            Text('Évolution sur 12 mois', style: TenaLabels.titleLarge),
            const SizedBox(height: 12),
            TenaCard(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                height: 300,
                child: LineChart(
                  LineChartData(
                    gridData: FlGridData(show: true, drawVerticalLine: false),
                    titlesData: FlTitlesData(
                      leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 50, getTitlesWidget: (v, _) => Text(_moneyAxis(v), style: const TextStyle(fontSize: 10)))),
                      bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, getTitlesWidget: (v, _) {
                        final idx = v.toInt();
                        if (idx < 0 || idx >= _monthlyIncome.length) return const Text('');
                        final key = _monthlyIncome[idx].x.toInt();
                        // Étiquette d'axe calculée par le service : « MM/AA ».
                        // Le décodage y gère le cas de décembre, qui sortait de
                        // l'année avec l'ancien encodage.
                        return Text(StatisticsService.monthLabel(key), style: const TextStyle(fontSize: 10));
                      })),
                      topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    ),
                    borderData: FlBorderData(show: false),
                    lineBarsData: [
                      LineChartBarData(spots: _monthlyIncome, isCurved: true, preventCurveOverShooting: true, color: TenaColors.success, barWidth: 2, dotData: FlDotData(show: false), belowBarData: BarAreaData(show: true, color: TenaColors.success.withValues(alpha: 0.12))),
                      LineChartBarData(spots: _monthlyExpense, isCurved: true, preventCurveOverShooting: true, color: TenaColors.danger, barWidth: 2, dotData: FlDotData(show: false), belowBarData: BarAreaData(show: true, color: TenaColors.danger.withValues(alpha: 0.12))),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _LegendItem(color: TenaColors.success, label: 'Revenus')),
                Expanded(child: _LegendItem(color: TenaColors.danger, label: 'Dépenses')),
              ],
            ),
            const SizedBox(height: 24),
            Text('Prévision de fin de mois', style: TenaLabels.titleLarge),
            const SizedBox(height: 12),
            TenaCard(
              padding: const EdgeInsets.all(16),
              child: _forecastCard(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _details() {
    final balanceCents = _totalIncomeCents - _totalExpenseCents;
    final projection = StatisticsService.projectMonth(
      month: _selectedMonth,
      incomeCents: _totalIncomeCents,
      expenseCents: _totalExpenseCents,
    );

    // Moyennes journalières : convention de l'application, calculée sur les
    // jours calendaires écoulés (et non sur les seuls jours mouvementés).
    final dailyBalanceCents = projection.elapsedDays > 0
        ? (balanceCents / projection.elapsedDays).round()
        : 0;
    final dailyExpenseCents = projection.elapsedDays > 0
        ? (_totalExpenseCents / projection.elapsedDays).round()
        : 0;

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _monthHeader(),
            const SizedBox(height: 16),
            TenaCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _DetailRow(label: 'Nombre d\'opérations', value: _txCount.toString()),
                  _DetailRow(label: 'Revenus totaux', value: _money(_totalIncomeCents), color: TenaColors.success),
                  _DetailRow(label: 'Dépenses totales', value: _money(_totalExpenseCents), color: TenaColors.danger),
                  _DetailRow(label: 'Solde net', value: _money(balanceCents), color: balanceCents >= 0 ? TenaColors.info : TenaColors.danger, bold: true),
                  _DetailRow(label: 'Taux d\'épargne', value: '${(projection.savingsRate * 100).toStringAsFixed(1)} %'),
                  _DetailRow(label: 'Dépense moyenne par jour écoulé', value: _money(dailyExpenseCents)),
                  _DetailRow(label: 'Solde moyen par jour écoulé', value: _money(dailyBalanceCents)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('Top 5 catégories de dépenses', style: TenaLabels.titleLarge),
            const SizedBox(height: 12),
            TenaCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  for (final e in (_expenseByCategory.entries.toList()
                    ..sort((a, b) => b.value.compareTo(a.value)))
                    .take(5))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Container(width: 12, height: 12, decoration: BoxDecoration(color: _categoryColor(e.key), borderRadius: BorderRadius.circular(3))),
                          const SizedBox(width: 12),
                          Expanded(child: Text(e.key)),
                          Text(_money(e.value), style: const TextStyle(fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bars(List<MapEntry<String, int>> entries, int total) => TenaCard(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Semantics(
                label: '${e.key} : ${_money(e.value)}',
                child: LinearProgressIndicator(
                  value: StatisticsService.share(
                      e.value.toDouble(), total.toDouble()),
                  minHeight: 10,
                  color: _categoryColor(e.key),
                ),
              ),
            ),
        ]),
      );

  Widget _monthHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(StatisticsService.monthTitle(_selectedMonth), style: TenaLabels.titleLarge),
        Row(
          children: [
            IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => setState(() { _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1); _load(); })),
            IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => setState(() { _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1); _load(); })),
          ],
        ),
      ],
    );
  }

  /// Carte de prévision : ce qui est réellement affiché dépend du mois
  /// sélectionné (échu, en cours ou à venir). Aucune projection n'est
  /// inventée pour un mois qui n'a pas commencé.
  Widget _forecastCard() {
    final projection = StatisticsService.projectMonth(
      month: _selectedMonth,
      incomeCents: _totalIncomeCents,
      expenseCents: _totalExpenseCents,
    );

    if (projection.status == ProjectionStatus.noData) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: TenaSpacing.md),
        child: Text(
          'Ce mois n\'a pas encore commencé : aucune prévision ne peut être '
          'établie à partir des données actuelles.',
          style: TextStyle(fontSize: 12.5, height: 1.4, color: TenaColors.textSecondary),
        ),
      );
    }

    final isRealized = projection.status == ProjectionStatus.realized;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _ForecastItem(title: isRealized ? 'Revenus réalisés' : 'Revenus projetés', value: _money(isRealized ? projection.incomeCents : projection.projectedIncomeCents), color: TenaColors.success)),
            Expanded(child: _ForecastItem(title: isRealized ? 'Dépenses réalisées' : 'Dépenses projetées', value: _money(isRealized ? projection.expenseCents : projection.projectedExpenseCents), color: TenaColors.danger)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _ForecastItem(title: isRealized ? 'Solde réalisé' : 'Solde projeté', value: _money(isRealized ? projection.balanceCents : projection.projectedBalanceCents), color: (isRealized ? projection.balanceCents : projection.projectedBalanceCents) >= 0 ? TenaColors.info : TenaColors.danger)),
            Expanded(child: _ForecastItem(title: 'Jours restants', value: '${projection.totalDays - projection.elapsedDays}', color: TenaColors.gold)),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          isRealized
              ? 'Mois échu : les montants affichés sont ceux réellement '
                  'enregistrés.'
              : 'Extrapolation sur la base de la moyenne journalière des '
                  '${projection.elapsedDays} jours écoulés. Estimation '
                  ' indicative, non contractuelle.',
          style: TextStyle(fontSize: 11, color: TenaColors.textTertiary),
        ),
      ],
    );
  }

  void _pickMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedMonth,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: 'Sélectionner un mois',
    );
    if (picked != null && mounted) {
      setState(() => _selectedMonth = DateTime(picked.year, picked.month));
      _load();
    }
  }

  int _daysInMonth(DateTime d) => StatisticsService.daysInMonth(d);

  /// Couleur stable d'une catégorie.
  ///
  /// `hashCode` peut être négatif : sans la normalisation, l'index serait
  /// hors bornes et le graphique planterait.
  Color _categoryColor(String cat) {
    final colors = [
      TenaColors.info,
      TenaColors.success,
      TenaColors.gold,
      Colors.purple,
      Colors.teal,
      Colors.pink,
      Colors.indigo,
      Colors.orange,
    ];

    return colors[cat.hashCode.abs() % colors.length];
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  final IconData icon;

  const _StatCard({required this.title, required this.value, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return TenaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [Icon(icon, color: color, size: 20), const SizedBox(width: 8), Flexible(child: Text(title, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: FontWeight.w600)))]),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(label),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _CategoryChip({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(20), border: Border.all(color: color.withOpacity(0.3))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4))),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(fontWeight: FontWeight.w600, color: color)),
        const SizedBox(width: 6),
        Text(value, style: TextStyle(fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  final bool bold;
  const _DetailRow({required this.label, required this.value, this.color, this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Theme.of(context).colorScheme.outline)),
          Text(value, style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}

class _ForecastItem extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  const _ForecastItem({required this.title, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
      child: Column(
        children: [
          Text(title, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}