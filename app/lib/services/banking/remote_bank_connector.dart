/// Point d'entrée unique pour le domaine bancaire.
///
/// Ce fichier ré-exporte les types et le connecteur définis dans
/// [bank_types.dart] ainsi que l'interface [BankProvider] définie dans
/// [bank_provider.dart], afin de conserver la compatibilité avec le code
/// existant qui importe `remote_bank_connector.dart`.
///
/// Aucun secret bancaire n'est stocké ici.
library;

export 'bank_types.dart';
export 'bank_provider.dart';
