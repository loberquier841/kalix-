import '../core/platform_info.dart';
import '../services/balance_widget.dart';
import '../widgets/budget_modes.dart';
import 'help_page.dart';
import 'package:flutter/material.dart';

import '../services/appearance_service.dart';
import '../theme/tena_theme.dart';
import '../widgets/accent_picker.dart';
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
  String _dateFormat = 'fr';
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
      _dateFormat = _appearance.dateFormat == 'iso' ? 'iso' : 'fr';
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
          SwitchListTile.adaptive(
            title: const Text('Tout afficher'),
            subtitle: const Text('Sinon, les modules avancés sont rangés.'),
            value: !_appearance.simple,
            onChanged: (all) async {
              await _appearance.setSimple(!all);
              setState(() {});
            },
          ),
          SwitchListTile.adaptive(
            title: const Text('La semaine commence le dimanche'),
            value: _appearance.sundayFirst,
            onChanged: (v) async {
              await _appearance.setSundayFirst(v);
              setState(() {});
            },
          ),
          ListTile(
            title: const Text('Couleur'),
            subtitle: AccentPicker(onChanged: () => setState(() {})),
          ),
          ExpansionTile(
            title: const Text('Seconde couleur (facultative)'),
            subtitle: const Text('Pour la note et les courbes.'),
            children: [
              AccentPicker(second: true, onChanged: () => setState(() {})),
              TextButton(
                onPressed: () async {
                  await _appearance.setAccent2(null);
                  setState(() {});
                },
                child: const Text('Aucune'),
              ),
            ],
          ),
          ListTile(
            title: const Text('Graphiques des statistiques'),
            trailing: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'pie', label: Text('Camembert')),
                ButtonSegment(value: 'bars', label: Text('Barres')),
              ],
              selected: {_appearance.chart},
              onSelectionChanged: (v) async {
                await _appearance.setChart(v.first);
                setState(() {});
              },
            ),
          ),
          ExpansionTile(
            title: const Text('Ordre de l’accueil'),
            subtitle: const Text('Fais glisser les blocs.'),
            children: [
              ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                onReorderItem: (from, to) async {
                  await _appearance.moveHomeBlock(from, to);
                  if (mounted) setState(() {});
                },
                children: [
                  for (final block in _appearance.homeOrder)
                    ListTile(
                      key: ValueKey(block),
                      title: Text(AppearanceService.homeBlocks[block]!),
                    ),
                ],
              ),
            ],
          ),
          if (PlatformInfo.isAndroid) const BalanceWidgetSwitch(),
          const ListTile(title: Text('Façon de suivre mon budget')),
          const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: BudgetModeSelector()),
          ExpansionTile(
            title: const Text('Modules du menu'),
            subtitle: const Text('Désactiver ne supprime aucune donnée.'),
            children: [
              for (final module in AppearanceService.optionalModules)
                SwitchListTile.adaptive(
                  title: Text(module),
                  value: _appearance.isShown(module),
                  onChanged: (shown) async {
                    await _appearance.chooseModules({
                      for (final m in AppearanceService.optionalModules)
                        if (m == module ? shown : _appearance.isShown(m)) m
                    });
                    if (mounted) setState(() {});
                  },
                ),
            ],
          ),
          ListTile(
            title: const Text('Aide, contact et mentions légales'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const HelpPage())),
          ),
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
                    DropdownMenuItem(value: 'fr', child: Text('JJ/MM/AAAA')),
                    DropdownMenuItem(value: 'iso', child: Text('AAAA-MM-JJ')),
                  ],
                  onChanged: (value) {
                    if (value != null) _saveDateFormat(value);
                  },
                ),

              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Android : montrer le total sur le widget « solde ». Désactivé par défaut.
class BalanceWidgetSwitch extends StatefulWidget {
  const BalanceWidgetSwitch({super.key});

  @override
  State<BalanceWidgetSwitch> createState() => _BalanceWidgetSwitchState();
}

class _BalanceWidgetSwitchState extends State<BalanceWidgetSwitch> {
  bool _on = false;

  @override
  void initState() {
    super.initState();
    BalanceWidget.enabled.then((v) {
      if (mounted) setState(() => _on = v);
    });
  }

  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
        title: const Text('Solde sur le widget'),
        subtitle: const Text(
            'Visible par toute personne qui voit ton écran d’accueil. Mis à '
            'jour quand l’application calcule tes alertes.'),
        value: _on,
        onChanged: (v) async {
          await BalanceWidget.setEnabled(v);
          if (mounted) setState(() => _on = v);
        },
      );
}
