/// Registre des fournisseurs de données bancaires disponibles.
///
/// L'application peut déclarer plusieurs fournisseurs (GoCardless, Powens,
/// Enable Banking…) sans réécrire l'interface ni les écrans. Seul le fournisseur
/// sélectionné et configuré par l'utilisateur est actif à un instant donné.
///
/// Aucun secret de fournisseur n'est stocké dans ce registre : il contient
/// uniquement la configuration d'URL du connecteur distant et l'identifiant du
/// fournisseur choisi.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'bank_provider.dart';
import 'bank_types.dart';
import 'bridge_bank_provider.dart';
import 'powens_bank_provider.dart';

/// Entrée déclarative d'un fournisseur supporté.
@immutable
class BankProviderEntry {
  final String id;
  final String displayName;
  final Set<String> supportedCountries;
  final Set<String> supportedFeatures;
  final bool requiresConnectorUrl;

  const BankProviderEntry({
    required this.id,
    required this.displayName,
    this.supportedCountries = const {'FR'},
    this.supportedFeatures = const {'balances', 'transactions', 'details'},
    this.requiresConnectorUrl = true,
  });
}

/// Fournisseurs intégrés à KALIX.
///
/// GoCardless est le fournisseur de référence (démarrage possible avec un
/// sandbox). Powens et Enable Banking sont déclarés pour préparer une
/// évolution multi-fournisseur : leur activation nécessite un connecteur
/// distant compatible et n'implique aucun secret dans l'application.
final List<BankProviderEntry> availableBankProviders = [
  BankProviderEntry(
    id: BankProviderId.gocardless,
    displayName: 'GoCardless',
    supportedCountries: const {'FR', 'DE', 'ES', 'IT', 'NL', 'BE', 'PT'},
    supportedFeatures: const {
      'balances',
      'transactions',
      'details',
      'institutions',
    },
  ),
  BankProviderEntry(
    id: BankProviderId.powens,
    displayName: 'Powens',
    supportedCountries: const {'FR', 'DE', 'ES', 'IT'},
    supportedFeatures: const {'balances', 'transactions', 'details'},
  ),
  BankProviderEntry(
    id: BankProviderId.bridge,
    displayName: 'Bridge',
    supportedCountries: const {'FR', 'GB', 'ES', 'IT'},
    supportedFeatures: const {'balances', 'transactions', 'details'},
  ),
  BankProviderEntry(
    id: BankProviderId.enableBanking,
    displayName: 'Enable Banking',
    supportedCountries: const {'FR', 'DE', 'ES', 'IT'},
    supportedFeatures: const {'balances', 'transactions', 'details'},
  ),
];

/// Renvoie l'entrée déclarative d'un fournisseur.
///
/// Lève [UnknownBankProviderException] si l'identifiant n'est pas déclaré :
/// aucun fournisseur implicite n'est inventé.
BankProviderEntry findProviderEntry(String id) {
  for (final entry in availableBankProviders) {
    if (entry.id == id) return entry;
  }
  throw UnknownBankProviderException(id);
}

/// Exception levée pour un fournisseur inconnu.
class UnknownBankProviderException implements Exception {
  final String providerId;
  const UnknownBankProviderException(this.providerId);
  @override
  String toString() => 'Fournisseur bancaire inconnu : $providerId';
}

/// Construit l'instance de fournisseur actif à partir de l'ID déclaré.
///
/// Supporte les fournisseurs déclarés : GoCardless, Powens, Bridge et Enable
/// Banking. Chaque fournisseur parle le même protocole HTTP générique
/// (sessions, comptes) au connecteur auto-hébergé configuré par
/// l'utilisateur (`baseUrl`) : GoCardless, Powens et Bridge (DEC-037,
/// fournisseur de référence) ont chacun leur propre serveur connecteur réel
/// dans `connector/` (`bin/server.dart`, `bin/server_powens.dart`,
/// `bin/server_bridge.dart`) qui traduit ce protocole générique vers l'API
/// réelle du fournisseur. Aucun secret n'est stocké dans l'application :
/// seule l'URL du connecteur distant est fournie par l'utilisateur.
Future<BankProvider> buildProvider({
  required String providerId,
  required http.Client client,
  required String baseUrl,
  Duration timeout = const Duration(seconds: 20),
}) async {
  final entry = findProviderEntry(providerId);

  switch (providerId) {
    case BankProviderId.gocardless:
      return RemoteBankConnector(
        client: client,
        baseUrl: baseUrl,
        timeout: timeout,
      );
    case BankProviderId.powens:
      return PowensBankProvider(
        client: client,
        baseUrl: baseUrl,
        timeout: timeout,
      );
    case BankProviderId.bridge:
      return BridgeBankProvider(
        client: client,
        baseUrl: baseUrl,
        timeout: timeout,
      );
    case BankProviderId.enableBanking:
      // Enable Banking n'a pas de connecteur réel dans `connector/` : son
      // adaptateur ne fait que réutiliser le protocole GoCardless sans
      // logique propre. On refuse explicitement plutôt que de laisser
      // croire à une connexion.
      throw UnsupportedError(
        '${entry.displayName} n’est pas encore intégré dans KALIX '
        '(Banque KALIX — préparation).',
      );
    default:
      throw UnknownBankProviderException(providerId);
  }
}

/// Informations de configuration d'un fournisseur sélectionnées par l'utilisateur.
///
/// Seule l'URL du connecteur distant est persistée (pas de secret).
@immutable
class BankProviderConfig {
  final String providerId;
  final String baseUrl;

  const BankProviderConfig({
    required this.providerId,
    required this.baseUrl,
  });

  bool get isValid =>
      providerId.isNotEmpty && baseUrl.isNotEmpty && Uri.tryParse(baseUrl) != null;

  Map<String, dynamic> toJson() => {
        'providerId': providerId,
        'baseUrl': baseUrl,
      };

  factory BankProviderConfig.fromJson(Map<String, dynamic> json) =>
      BankProviderConfig(
        providerId: '${json['providerId'] ?? ''}',
        baseUrl: '${json['baseUrl'] ?? ''}',
      );
}

/// Stockage des préférences de fournisseur (non secrètes).
class BankProviderSettings {
  static const String _configKey = 'kalix.bank.provider_config';

  final SharedPreferences _prefs;

  BankProviderSettings(this._prefs);

  BankProviderConfig? get config {
    final raw = _prefs.getString(_configKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return BankProviderConfig.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> save(BankProviderConfig config) async {
    if (!config.isValid) {
      throw const BankProviderException(
        'INVALID_PROVIDER_CONFIG',
        'Configuration de fournisseur invalide.',
      );
    }
    await _prefs.setString(_configKey, jsonEncode(config.toJson()));
  }

  Future<void> clear() async => _prefs.remove(_configKey);
}
