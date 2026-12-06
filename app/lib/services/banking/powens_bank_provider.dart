/// Adaptateur bancaire pour le fournisseur Powens.
///
/// Connecte via l'API REST de Powens (Plateforme Open Finance européenne).
/// Supporte les pays : France, Allemagne, Espagne, Italie.
/// Les endpoints d'API sont conformes PSD2 avec officiel bank APIs (pas de screen scraping).
///
/// Note : Cette classe étend [RemoteBankConnector] et redéfinit uniquement
/// l'identité du fournisseur et ses capacités. La logique HTTP, la gestion
/// des erreurs, le cycle de session et le format des réponses sont hérités
/// de [RemoteBankConnector].
library;

import 'bank_types.dart';

/// Identifiant unique du fournisseur Powens.
const String powensProviderId = 'powens';

/// Adaptateur Powens pour KALIX.
///
/// [RemoteBankConnector] fournit toute la logique HTTP, la validation des
/// réponses, la gestion des sessions et des erreurs. Cet adaptateur ne
/// surcharge que l'identité du fournisseur et ses pays/fonctionnalités
/// déclarés.
class PowensBankProvider extends RemoteBankConnector {
  /// Constructeur privé : l'URL de base du connecteur doit être fournie par
  /// l'utilisateur via les réglages IA/bancaires. Aucune URL par défaut n'est
  /// définie pour éviter toute transmission de données sans consentement.
  PowensBankProvider({
    required super.client,
    required super.baseUrl,
    super.timeout,
  });
  // La validation de l'URL est effectuée par RemoteBankConnector (constructeur).

  @override
  String get providerId => powensProviderId;

  @override
  String get displayName => 'Powens';

  @override
  Set<String> get supportedCountries => const {
        'FR', // France : 28 institutions listées
        'DE', // Allemagne : 16 institutions
        'ES', // Espagne : 5-6 institutions
        'IT', // Italie : 5-6 institutions
      };

  @override
  Set<String> get supportedFeatures => const {
        'balances',
        'transactions',
        'details',
        // 'institutions' est géré via [RemoteBankConnector.listInstitutions]
      };
}

