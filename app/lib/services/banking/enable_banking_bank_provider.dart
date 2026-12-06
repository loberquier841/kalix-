/// Adaptateur bancaire pour le fournisseur Enable Banking.
///
/// Connecte via l'API REST d'Enable Banking (solution de connectivité Open Banking
/// harmonisée pour l'Europe). Couvre tous les pays de l'EEE (30 pays) et 2,700+
/// banques et institutions financières. Spécialement fort sur les comptes professionnels
/// et les virements SEPA.
///
/// Note : Cette classe étend [RemoteBankConnector] et redéfinit uniquement
/// l'identité du fournisseur et ses capacités. La logique HTTP, la gestion
/// des erreurs, le cycle de session et le format des réponses sont hérités
/// de [RemoteBankConnector].
library;

import 'bank_types.dart';

/// Identifiant unique du fournisseur Enable Banking.
const String enableBankingProviderId = 'enable_banking';

/// Adaptateur Enable Banking pour KALIX.
///
/// [RemoteBankConnector] fournit toute la logique HTTP, la validation des
/// réponses, la gestion des sessions et des erreurs. Cet adaptateur ne
/// surcharge que l'identité du fournisseur et ses pays/fonctionnalités
/// déclarés.
class EnableBankingProvider extends RemoteBankConnector {
  /// Constructeur privé : l'URL de base du connecteur doit être fournie par
  /// l'utilisateur via les réglages. Aucune URL par défaut n'est définie.
  EnableBankingProvider({
    required super.client,
    required super.baseUrl,
    super.timeout,
  });
  // La validation de l'URL est effectuée par RemoteBankConnector (constructeur).

  @override
  String get providerId => enableBankingProviderId;

  @override
  String get displayName => 'Enable Banking';

  @override
  Set<String> get supportedCountries => const {
        'AT', // Autriche
        'BE', // Belgique
        'BG', // Bulgarie
        'HR', // Croatie
        'CY', // Chypre
        'CZ', // République tchèque
        'DK', // Danemark
        'EE', // Estonie
        'FI', // Finlande
        'FR', // France
        'DE', // Allemagne
        'GR', // Grèce
        'HU', // Hongrie
        'IS', // Islande
        'IE', // Irlande
        'IT', // Italie
        'LV', // Lettonie
        'LI', // Liechtenstein
        'LT', // Lituanie
        'LU', // Luxembourg
        'MT', // Malte
        'NL', // Pays-Bas
        'NO', // Norvège
        'PL', // Pologne
        'PT', // Portugal
        'RO', // Roumanie
        'SK', // Slovaquie
        'SI', // Slovénie
        'ES', // Espagne
        'SE', // Suède
      };

  @override
  Set<String> get supportedFeatures => const {
        'balances',
        'transactions',
        'details',
        // Enable Banking est particulièrement fort sur les données de compte
        // professionnel et l'historique SEPA étendu.
      };
}

