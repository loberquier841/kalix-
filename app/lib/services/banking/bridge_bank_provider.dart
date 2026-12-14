/// Adaptateur bancaire pour le fournisseur Bridge (bridgeapi.io).
///
/// Fournisseur de référence depuis DEC-037 (remplace Powens, DEC-035, dont
/// l'inscription développeur n'a jamais abouti). Connecte via l'API REST de
/// Bridge (agrégation de données bancaires, conforme PSD2).
///
/// Note : Cette classe étend [RemoteBankConnector] et redéfinit uniquement
/// l'identité du fournisseur et ses capacités. La logique HTTP, la gestion
/// des erreurs, le cycle de session et le format des réponses sont hérités
/// de [RemoteBankConnector].
library;

import 'bank_types.dart';

/// Identifiant unique du fournisseur Bridge.
const String bridgeProviderId = 'bridge';

/// Adaptateur Bridge pour KALIX.
///
/// [RemoteBankConnector] fournit toute la logique HTTP, la validation des
/// réponses, la gestion des sessions et des erreurs. Cet adaptateur ne
/// surcharge que l'identité du fournisseur et ses pays/fonctionnalités
/// déclarés.
class BridgeBankProvider extends RemoteBankConnector {
  /// Constructeur privé : l'URL de base du connecteur doit être fournie par
  /// l'utilisateur via les réglages IA/bancaires. Aucune URL par défaut n'est
  /// définie pour éviter toute transmission de données sans consentement.
  BridgeBankProvider({
    required super.client,
    required super.baseUrl,
    super.timeout,
  });
  // La validation de l'URL est effectuée par RemoteBankConnector (constructeur).

  @override
  String get providerId => bridgeProviderId;

  @override
  String get displayName => 'Bridge';

  @override
  Set<String> get supportedCountries => const {
        'FR', // France
        'GB', // Royaume-Uni
        'ES', // Espagne
        'IT', // Italie
      };

  @override
  Set<String> get supportedFeatures => const {
        'balances',
        'transactions',
        'details',
      };
}
