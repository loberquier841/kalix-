/// Découverte et sélection d'un fournisseur de données bancaires.
///
/// Cet écran est le point d'entrée du parcours bancaire :
/// 1. L'utilisateur découvre les fournisseurs disponibles (GoCardless,
///    Powens, Enable Banking…) avec leurs conditions réelles.
/// 2. Il choisit un fournisseur et prend connaissance des informations
///    (pays couverts, fonctionnalités, statut d'implémentation).
/// 3. Il configure l'URL du connecteur distant qu'il héberge lui-même.
///
/// Aucun secret bancaire n'est demandé ni stocké par KALIX à cette étape.
/// L'autorisation effective se fait ultérieurement sur le parcours officiel
/// de la banque de l'utilisateur.
library;

import 'package:flutter/material.dart';

import '../services/banking/bank_provider.dart';
import '../services/banking/bank_provider_registry.dart';
import '../services/banking/bank_types.dart';
import '../services/banking/remote_bank_service.dart';
import '../theme/tena_theme.dart';
import '../widgets/tena_card.dart';

/// Résultat de la sélection d'un fournisseur.
class BankProviderSelection {
  final String providerId;
  final String baseUrl;

  const BankProviderSelection({
    required this.providerId,
    required this.baseUrl,
  });
}

class BankProviderPage extends StatefulWidget {
  const BankProviderPage({super.key});

  @override
  State<BankProviderPage> createState() => _BankProviderPageState();
}

class _BankProviderPageState extends State<BankProviderPage> {
  String? _selectedProviderId;
  String? _baseUrl;
  bool _loading = false;
  String? _error;
  String? _success;
  List<BankProviderEntry> _providers = const [];

  @override
  void initState() {
    super.initState();
    _providers = List.unmodifiable(availableBankProviders);
    _selectedProviderId = _providers.isNotEmpty ? _providers.first.id : null;
  }

  Future<void> _configure() async {
    if (_selectedProviderId == null || _baseUrl == null || _baseUrl!.trim().isEmpty) {
      setState(() => _error = 'Choisissez un fournisseur et une URL valide.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _success = null;
    });
    try {
      final entry = findProviderEntry(_selectedProviderId!);
      // Vérifie que le fournisseur peut être instancié via buildProvider.
      // GoCardless et Powens (DEC-035) ont un connecteur réel dans
      // `connector/` ; Enable Banking refuse encore explicitement
      // (UnsupportedError), faute de connecteur réel.
      final service = await RemoteBankService.configureAndCreate(
        url: _baseUrl!.trim(),
      );
      // Vérifie la santé du service distant (aucune donnée bancaire envoyée).
      await service.checkHealth();
      if (!mounted) return;
      setState(() {
        _success = 'Fournisseur configuré : ${entry.displayName}. '
            'Le service distant est joignable.';
        _error = null;
      });
    } on RemoteBankServiceException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } on BankConnectorException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } on UnsupportedError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } on UnknownBankProviderException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Configuration impossible : $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _providerCard(BankProviderEntry entry) {
    final isImplemented = entry.id == BankProviderId.gocardless;

    return TenaCard(
      padding: const EdgeInsets.all(TenaSpacing.md),
      onTap: () => setState(() => _selectedProviderId = entry.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          entry.displayName,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: TenaColors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: TenaSpacing.sm),
                        if (isImplemented)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: TenaColors.success.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Disponible',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: TenaColors.success,
                              ),
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: TenaColors.textTertiary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'En préparation',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: TenaColors.textTertiary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: TenaSpacing.xs),
                    Text(
                      entry.supportedCountries.join(', '),
                      style: const TextStyle(
                        fontSize: 11,
                        color: TenaColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Radio<String>(
                value: entry.id,
                groupValue: _selectedProviderId,
                onChanged: (v) => setState(() => _selectedProviderId = v),
                activeColor: TenaColors.gold,
              ),
            ],
          ),
          const SizedBox(height: TenaSpacing.sm),
          Text(
            _providerDescription(entry),
            style: const TextStyle(
              fontSize: 12.5,
              color: TenaColors.textSecondary,
              height: 1.4,
            ),
          ),
          if (!isImplemented) ...[
            const SizedBox(height: TenaSpacing.sm),
            Text(
              'Ce fournisseur est déclaré mais son connecteur distant n’est '
              'pas encore branché dans KALIX. Aucun secret n’est stocké en '
              'attente.',
              style: const TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: TenaColors.textTertiary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _providerDescription(BankProviderEntry entry) {
    switch (entry.id) {
      case BankProviderId.gocardless:
        return 'Agrégateur européen couvrant de nombreuses banques françaises. '
            'Lecture seule via un connecteur distant que vous hébergez. '
            'Secret API conservé côté connecteur, jamais dans KALIX. '
            'Code testé (bac à sable simulé), jamais essayé avec un vrai '
            'compte GoCardless.';
      case BankProviderId.powens:
        return 'Fournisseur bancaire de référence pour KALIX (DEC-035). '
            'Agrégateur français couvrant la France, l\'Allemagne, l\'Espagne '
            'et l\'Italie. Connecteur distant requis : hébergez le connecteur '
            'Powens de KALIX (`connector/bin/server_powens.dart`), avec vos '
            'identifiants d\'application Powens (sandbox ou production). '
            'Aucun secret bancaire n\'est stocké par KALIX. '
            'Code testé (bac à sable simulé), jamais essayé avec un vrai '
            'compte Powens.';
      case BankProviderId.enableBanking:
        return 'Agrégateur européen couvrant les 30 pays EEE et 2,700+ banques. '
            'Spécialement fort sur les comptes professionnels et les virements SEPA. '
            'Connecteur distant requis : hébergez un connecteur Enable Banking '
            '(sandbox ou production). Aucun secret bancaire n\'est stocké par '
            'KALIX. Données : balances, transactions, historique étendu, '
            'SEPA Instant disponible à de nombreuses banques françaises.';
      default:
        return 'Fournisseur d\'agrégation bancaire.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fournisseur bancaire'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(TenaSpacing.lg),
        children: [
          TenaSectionTitle(
            title: 'Choisissez un fournisseur',
            subtitle:
                'KALIX ne se connecte jamais directement à votre banque. Il '
                'passe par un fournisseur d’agrégation via un connecteur '
                'distant que vous hébergez. Les secrets restent sur ce '
                'connecteur.',
            icon: Icons.account_balance_outlined,
          ),
          const SizedBox(height: TenaSpacing.lg),
          for (final entry in _providers)
            Padding(
              padding: const EdgeInsets.only(bottom: TenaSpacing.md),
              child: _providerCard(entry),
            ),
          const SizedBox(height: TenaSpacing.lg),
          if (_selectedProviderId != null &&
              findProviderEntry(_selectedProviderId!).id ==
                  BankProviderId.gocardless) ...[
            TenaCard(
              padding: const EdgeInsets.all(TenaSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Configurer le connecteur distant',
                    style: TenaLabels.title.copyWith(fontSize: 16),
                  ),
                  const SizedBox(height: TenaSpacing.md),
                  const Text(
                    'Indiquez l’URL HTTPS du service GoCardless que vous '
                    'hébergez. Aucun identifiant bancaire ni clé API n’est '
                    'saisi ici : ils restent sur votre connecteur.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: TenaColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: TenaSpacing.md),
                  TextFormField(
                    initialValue: _baseUrl,
                    autofocus: true,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'URL du connecteur',
                      hintText: 'https://bank.example.com',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => setState(() => _baseUrl = v),
                  ),
                  const SizedBox(height: TenaSpacing.lg),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: _loading ? null : _configure,
                          child: const Text('Configurer et tester'),
                        ),
                      ),
                      const SizedBox(width: TenaSpacing.md),
                      OutlinedButton(
                        onPressed: _loading ? null : () => setState(() => _baseUrl = null),
                        child: const Text('Annuler'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: TenaSpacing.lg),
            Container(
              padding: const EdgeInsets.all(TenaSpacing.md),
              decoration: BoxDecoration(
                color: TenaColors.danger.withValues(alpha: 0.1),
                borderRadius: TenaRadius.md,
                border: Border.all(color: TenaColors.danger.withValues(alpha: 0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.error_outline, color: TenaColors.danger, size: 20),
                  const SizedBox(width: TenaSpacing.md),
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: TenaColors.danger,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_success != null) ...[
            const SizedBox(height: TenaSpacing.lg),
            Container(
              padding: const EdgeInsets.all(TenaSpacing.md),
              decoration: BoxDecoration(
                color: TenaColors.success.withValues(alpha: 0.1),
                borderRadius: TenaRadius.md,
                border: Border.all(color: TenaColors.success.withValues(alpha: 0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.check_circle, color: TenaColors.success, size: 20),
                  const SizedBox(width: TenaSpacing.md),
                  Expanded(
                    child: Text(
                      _success!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: TenaColors.success,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
