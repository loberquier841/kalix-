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
import 'package:url_launcher/url_launcher.dart';

import '../services/banking/bank_types.dart';
import '../services/banking/remote_bank_service.dart';
import '../theme/tena_theme.dart';
import '../ui/user_error.dart';
import '../services/banking/kalix_bank.dart';
import 'banking_page.dart';
import 'cloud_account_page.dart';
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
  BankAvailability? _state;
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
    if (mounted) setState(() => _url.text = url);
    final state = await KalixBank.availability(CloudAccountPage.service);
    if (mounted) setState(() => _state = state);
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
        _state = BankAvailability.ready;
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

  Future<void> _open(Widget page) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => page));

  /// Feuille d'une banque : renvoie vrai pour l'action principale.
  Future<bool?> _sheet(String bank, String text, String action,
          {bool offerImport = false}) =>
      showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(TenaSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(bank, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: TenaSpacing.sm),
                Text(text),
                const SizedBox(height: TenaSpacing.lg),
                FilledButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(action)),
                if (offerImport)
                  TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Importer un relevé à la place')),
              ],
            ),
          ),
        ),
      );

  Future<void> _pick(String bank) async {
    final state =
        _state ?? await KalixBank.availability(CloudAccountPage.service);
    if (!mounted) return;
    switch (state) {
      case BankAvailability.needsAccount:
        final go = await _sheet(
            bank,
            'Connecte-toi d’abord à ton compte KALIX : c’est lui qui protège '
                'ta connexion bancaire.',
            'Me connecter',
            offerImport: true);
        if (!mounted || go == null) return;
        await _open(go ? const CloudAccountPage() : const ImportCsvPage());
        if (mounted) await _load();
      case BankAvailability.notActivated:
        final import = await _sheet(
            bank,
            'La connexion directe n’est pas encore activée. Télécharge un '
                'relevé sur le site de ta banque, puis importe-le ici.',
            'Importer un relevé');
        if (import == true && mounted) await _open(const ImportCsvPage());
      case BankAvailability.ready:
        await _connect(bank);
    }
  }

  Future<void> _connect(String bank) async {
    final ok = await _sheet(
        bank,
        'La page officielle de connexion va s’ouvrir : tu y choisis ta banque '
            'et tu t’identifies chez elle. KALIX lit les comptes, soldes et '
            'opérations. Aucun paiement ni virement n’est possible.',
        'Continuer');
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    RemoteBankService? service;
    try {
      service = await KalixBank.service(CloudAccountPage.service);
      final connection = await service.beginSession(institutionId: bank);
      final link = Uri.tryParse('${connection.settings['link']}');
      if (link == null || link.scheme != 'https') {
        throw const BankConnectorException(
            'CONNECTOR_INVALID_RESPONSE', 'Lien de connexion invalide.');
      }
      await launchUrl(link, mode: LaunchMode.externalApplication);
      if (mounted) await _open(const BankingPage());
    } on BankConnectorException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(userError(e))));
    } finally {
      service?.dispose();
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
          if (_state == BankAvailability.notActivated)
            const Text('La connexion directe n’est pas encore activée.'),
          if (_state == BankAvailability.ready)
            TextButton.icon(
              onPressed: () => _open(const BankingPage()),
              icon: const Icon(Icons.account_balance_wallet_outlined),
              label: const Text('Voir mes comptes connectés'),
            ),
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
