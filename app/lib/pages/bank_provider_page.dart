/// Connexion à sa banque.
///
/// La personne ne choisit pas de fournisseur : elle choisit sa banque sur la
/// page officielle de l'agrégateur (Bridge par défaut, DEC-037), ouverte
/// depuis « Connecter ma banque ». Le réglage du connecteur, destiné à la
/// personne qui héberge le service, reste replié. Aucun secret bancaire n'est
/// demandé ni stocké par KALIX.
library;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/banking/bank_types.dart';
import '../services/banking/remote_bank_service.dart';
import '../theme/tena_theme.dart';
import '../ui/user_error.dart';
import 'banking_page.dart';
import 'import_csv_page.dart';

/// Noms affichés pour chercher sa banque. La liste réellement connectable
/// vient ensuite du service bancaire.
const _banks = [
  'Banque Populaire', 'BNP Paribas', 'BoursoBank', 'Bred', 'Caisse d’Épargne',
  'CIC', 'Crédit Agricole', 'Crédit Coopératif', 'Crédit Mutuel', 'Fortuneo',
  'Hello bank!', 'La Banque Postale', 'LCL', 'Monabanq', 'N26', 'Nickel',
  'Revolut', 'Société Générale', 'Sumeria',
];

class BankProviderPage extends StatefulWidget {
  const BankProviderPage({super.key});

  @override
  State<BankProviderPage> createState() => _BankProviderPageState();
}

class _BankProviderPageState extends State<BankProviderPage> {
  final _url = TextEditingController();
  bool _ready = false;
  bool _loading = false;
  String? _message;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final url = BankConnectorSettings(prefs).baseUrl ?? '';
    if (!mounted) return;
    setState(() {
      _url.text = url;
      _ready = url.isNotEmpty;
    });
  }

  Future<void> _save() async {
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final service =
          await RemoteBankService.configureAndCreate(url: _url.text.trim());
      await service.checkHealth();
      if (!mounted) return;
      setState(() {
        _ready = true;
        _message = 'Le service bancaire répond.';
      });
    } on RemoteBankServiceException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } on BankConnectorException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } catch (e) {
      if (mounted) setState(() => _message = userError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pick(String bank) async {
    if (_ready) {
      await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const BankingPage()));
      return;
    }
    final import = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(TenaSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(bank, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: TenaSpacing.sm),
              const Text(
                  'La connexion directe n’est pas encore activée. Télécharge '
                  'un relevé sur le site de ta banque, puis importe-le ici.'),
              const SizedBox(height: TenaSpacing.lg),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(true),
                icon: const Icon(Icons.upload_file_rounded),
                label: const Text('Importer un relevé'),
              ),
            ],
          ),
        ),
      ),
    );
    if (import == true && mounted) {
      await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const ImportCsvPage()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final found = [
      for (final b in _banks)
        if (b.toLowerCase().contains(_search.trim().toLowerCase())) b
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Ma banque')),
      body: ListView(
        padding: const EdgeInsets.all(TenaSpacing.lg),
        children: [
          Text('Connecter ma banque',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: TenaSpacing.sm),
          const Text(
              'Choisis ta banque, puis identifie-toi sur son site. KALIX ne '
              'voit jamais ton mot de passe et ne peut pas déplacer d’argent.'),
          const SizedBox(height: TenaSpacing.md),
          TextField(
            onChanged: (v) => setState(() => _search = v),
            decoration: const InputDecoration(
              labelText: 'Cherche ta banque',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: TenaSpacing.sm),
          if (!_ready)
            const Text('La connexion directe n’est pas encore activée.'),
          for (final bank in found)
            ListTile(
              leading: CircleAvatar(child: Text(bank[0])),
              title: Text(bank),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _pick(bank),
            ),
          if (found.isEmpty)
            ListTile(
              title: const Text('Une autre banque'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _pick(_search.trim()),
            ),
          const SizedBox(height: TenaSpacing.lg),
          ExpansionTile(
            title: const Text('Réglage avancé'),
            subtitle: const Text('Adresse du service bancaire'),
            childrenPadding: const EdgeInsets.all(TenaSpacing.md),
            children: [
              TextField(
                controller: _url,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'URL du connecteur',
                  hintText: 'https://banque.exemple.fr',
                ),
              ),
              const SizedBox(height: TenaSpacing.md),
              OutlinedButton(
                onPressed: _loading ? null : _save,
                child: const Text('Enregistrer et tester'),
              ),
              if (_message != null) ...[
                const SizedBox(height: TenaSpacing.sm),
                Text(_message!),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
