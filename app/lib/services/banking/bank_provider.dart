/// Point d'entrée unique pour le domaine bancaire.
///
/// Ré-exporte l'interface [BankProvider], les modèles et le connecteur
/// définis dans [bank_types.dart], afin de conserver la compatibilité avec le
/// code existant qui importe `bank_provider.dart`.
///
/// Aucun secret bancaire n'est stocké ici.
library;

export 'bank_types.dart';
