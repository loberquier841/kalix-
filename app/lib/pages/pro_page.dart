import 'package:flutter/material.dart';

import '../models/money.dart';
import '../services/app_scope.dart';
import '../services/csv_file_service.dart';
import '../services/database_service.dart';
import '../services/pro_report.dart';
import '../ui/user_error.dart';

/// Dépenses professionnelles et TVA, à partir des étiquettes.
class ProPage extends StatefulWidget {
  const ProPage({super.key});

  @override
  State<ProPage> createState() => _ProPageState();
}

class _ProPageState extends State<ProPage> {
  int _year = DateTime.now().year;
  ProReport? _report;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final transactions = await DatabaseService.instance
        .getTransactions(userId: AppScope.activeUserId);
    if (mounted) setState(() => _report = proReport(transactions, _year));
  }

  Future<void> _export() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final path = await CsvFileService.saveCsvText(
          content: proCsv(_report!), suggestedName: 'kalix_pro_$_year.csv');
      if (path != null) {
        messenger.showSnackBar(SnackBar(content: Text('Exporté : $path')));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(userError(e))));
    }
  }

  void _setYear(int year) {
    _year = year;
    _load();
  }

  String _euros(int cents) =>
      Money.fromCents(cents).format(symbol: true, group: true);

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return Scaffold(
      appBar: AppBar(title: const Text('Pro')),
      body: report == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                    'Ajoute l’étiquette « pro » à une opération pour la '
                    'compter, et « tva:20 » pour sa TVA. Aide de suivi : ce '
                    'n’est pas un logiciel de comptabilité certifié.'),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                        tooltip: 'Année précédente',
                        onPressed: () => _setYear(_year - 1),
                        icon: const Icon(Icons.chevron_left)),
                    Text('$_year',
                        style: Theme.of(context).textTheme.titleLarge),
                    IconButton(
                        tooltip: 'Année suivante',
                        onPressed: () => _setYear(_year + 1),
                        icon: const Icon(Icons.chevron_right)),
                  ],
                ),
                ListTile(
                    title: const Text('Dépenses professionnelles'),
                    trailing: Text(_euros(report.totalCents))),
                ListTile(
                    title: const Text('TVA payée sur ces dépenses'),
                    trailing: Text(_euros(report.vatPaidCents))),
                ListTile(
                    title: const Text('TVA collectée sur les recettes'),
                    trailing: Text(_euros(report.vatCollectedCents))),
                const Divider(),
                for (final e in report.byCategory.entries)
                  ListTile(
                      title: Text(e.key), trailing: Text(_euros(e.value))),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: report.lines.isEmpty ? null : _export,
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Exporter pour le comptable (CSV)'),
                ),
              ],
            ),
    );
  }
}
