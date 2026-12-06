import 'package:flutter/material.dart';

import '../services/appearance_service.dart';
import '../theme/tena_theme.dart';
import '../widgets/tena_card.dart';

/// Page Préférences — personnalisation de l'affichage et des formats.
///
/// Les préférences sont stockées localement via [AppearanceService].
/// Les catégories personnalisées et favoris dépendent du profil utilisateur
/// et ne sont pas encore exposés ici : aucune donnée fictive n'est présentée.
class PreferencesPage extends StatefulWidget {
  const PreferencesPage({super.key});

  @override
  State<PreferencesPage> createState() => _PreferencesPageState();
}

class _PreferencesPageState extends State<PreferencesPage> {
  final _appearance = AppearanceService.instance;

  bool _loading = true;
  String _currency = 'EUR';
  String _dateFormat = 'dd/MM/yyyy';
  // Pas de format numérique dédié dans AppearanceService.

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    setState(() {
      _currency = _appearance.currency;
      _dateFormat = _appearance.dateFormat;
      _loading = false;
    });
  }

  Future<void> _saveCurrency(String value) async {
    await _appearance.setCurrency(value);
    setState(() => _currency = value);
  }

  Future<void> _saveDateFormat(String value) async {
    await _appearance.setDateFormat(value);
    setState(() => _dateFormat = value);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Préférences')),
      body: ListView(
        padding: const EdgeInsets.all(TenaSpacing.lg),
        children: [
          TenaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Formats', style: TenaLabels.title),
                const SizedBox(height: TenaSpacing.md),
                DropdownButtonFormField<String>(
                  initialValue: _currency,
                  decoration: const InputDecoration(labelText: 'Devise'),
                  items: const [
                    DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                    DropdownMenuItem(value: 'USD', child: Text('USD')),
                    DropdownMenuItem(value: 'GBP', child: Text('GBP')),
                    DropdownMenuItem(value: 'CHF', child: Text('CHF')),
                  ],
                  onChanged: (value) {
                    if (value != null) _saveCurrency(value);
                  },
                ),
                const SizedBox(height: TenaSpacing.md),
                DropdownButtonFormField<String>(
                  initialValue: _dateFormat,
                  decoration: const InputDecoration(labelText: 'Format de date'),
                  items: const [
                    DropdownMenuItem(value: 'dd/MM/yyyy', child: Text('JJ/MM/AAAA')),
                    DropdownMenuItem(value: 'yyyy-MM-dd', child: Text('AAAA-MM-JJ')),
                  ],
                  onChanged: (value) {
                    if (value != null) _saveDateFormat(value);
                  },
                ),

              ],
            ),
          ),
          const SizedBox(height: TenaSpacing.lg),
          const TenaCard(
            child: Text(
              'Les catégories personnalisées et favoris seront ajoutés '
              'lorsque le profil utilisateur les exposera. Aucune donnée '
              'fictive n’est affichée.',
              style: TextStyle(color: TenaColors.textSecondary, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
